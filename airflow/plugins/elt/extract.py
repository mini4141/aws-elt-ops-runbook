"""Extract changed rows from SQL Server to Parquet in the lake."""
from __future__ import annotations

import io
from datetime import datetime

import pyarrow as pa
import pyarrow.parquet as pq
from airflow.exceptions import AirflowFailException

from elt import clients
from elt.settings import TABLES, load_column_map

EPOCH = datetime(1900, 1, 1)


def missing_columns(table: str, present: set[str], mapping: dict[str, str]) -> list[str]:
    """Source columns the column map expects but the source no longer has."""
    return sorted(src for src in mapping.values() if src.lower() not in present)


def check_schema() -> None:
    """Preventive check: fail early, with the fix hint, when the source schema drifted."""
    cmap = load_column_map()
    problems = []
    with clients.source_conn() as conn:
        cur = conn.cursor()
        for table, spec in TABLES.items():
            cur.execute(
                "SELECT LOWER(COLUMN_NAME) FROM INFORMATION_SCHEMA.COLUMNS "
                "WHERE TABLE_SCHEMA = 'dbo' AND TABLE_NAME = %s",
                (spec["source_table"],),
            )
            present = {row[0] for row in cur.fetchall()}
            missing = missing_columns(table, present, cmap[table])
            if missing:
                mapped = {s.lower() for s in cmap[table].values()}
                candidates = sorted(present - mapped)
                problems.append(f"dbo.{spec['source_table']}: missing {missing}, unmapped source columns {candidates}")
    if problems:
        raise AirflowFailException(
            "Source schema drift: " + "; ".join(problems) + ". Follow runbooks/schema-drift.md."
        )


def read_watermark(table: str) -> datetime:
    with clients.warehouse_conn() as conn:
        cur = conn.cursor()
        cur.execute("CREATE SCHEMA IF NOT EXISTS ops")
        cur.execute("CREATE TABLE IF NOT EXISTS ops.watermarks (table_name varchar(50), last_value timestamp)")
        cur.execute("SELECT last_value FROM ops.watermarks WHERE table_name = %s", (table,))
        row = cur.fetchone()
        conn.commit()
    return row[0] if row else EPOCH


def build_query(table: str, mapping: dict[str, str]) -> str:
    spec = TABLES[table]
    cols = ", ".join(f"[{mapping[c]}] AS [{c}]" for c in spec["columns"])
    return f"SELECT {cols} FROM dbo.[{spec['source_table']}] WHERE [{mapping['updated_at']}] >= %s ORDER BY [{mapping['updated_at']}]"


def to_arrow(table: str, rows: list[tuple]) -> pa.Table:
    spec = TABLES[table]
    schema = pa.schema(list(spec["columns"].items()))
    data = {name: [r[i] for r in rows] for i, name in enumerate(spec["columns"])}
    return pa.table(data, schema=schema)


def extract(table: str, run_id: str) -> dict:
    """Write rows changed since the watermark to s3://<bucket>/landing/<table>/<run_id>.parquet."""
    cmap = load_column_map()
    watermark = read_watermark(table)
    with clients.source_conn() as conn:
        cur = conn.cursor()
        cur.execute(build_query(table, cmap[table]), (watermark,))
        rows = cur.fetchall()
    arrow = to_arrow(table, rows)
    buf = io.BytesIO()
    pq.write_table(arrow, buf)
    key = f"landing/{table}/{run_id.replace(':', '').replace('+', '')}.parquet"
    clients.lake_client().put_object(Bucket=clients.lake_bucket(), Key=key, Body=buf.getvalue())
    max_ts = max((r[list(TABLES[table]["columns"]).index("updated_at")] for r in rows), default=watermark)
    print(f"extract {table}: {len(rows)} rows since {watermark} -> s3://{clients.lake_bucket()}/{key}")
    return {"table": table, "key": key, "rows": len(rows), "max_updated_at": max_ts.isoformat()}
