"""Load Parquet from the lake into the warehouse elt_raw schema (idempotent upsert by key)."""
from __future__ import annotations

import csv
import io
from datetime import datetime, timezone

import pyarrow.parquet as pq

from elt import clients, metrics
from elt.settings import TABLES, env

BASE_DDL = """
CREATE SCHEMA IF NOT EXISTS elt_raw;
CREATE SCHEMA IF NOT EXISTS ops;
CREATE TABLE IF NOT EXISTS ops.watermarks (table_name varchar(50), last_value timestamp);
"""


def ensure_tables(cur) -> None:
    for stmt in BASE_DDL.strip().split(";"):
        if stmt.strip():
            cur.execute(stmt)
    for table, spec in TABLES.items():
        cur.execute(f"CREATE TABLE IF NOT EXISTS elt_raw.{table} ({spec['ddl']}, _loaded_at timestamp)")


def stage_postgres(cur, table: str, key: str) -> None:
    """Local stand-in: read the Parquet object and COPY it into the stage table."""
    body = clients.lake_client().get_object(Bucket=clients.lake_bucket(), Key=key)["Body"].read()
    arrow = pq.read_table(io.BytesIO(body))
    out = io.StringIO()
    writer = csv.writer(out)
    for row in zip(*[arrow.column(n).to_pylist() for n in arrow.column_names]):
        writer.writerow(["\\N" if v is None else v for v in row])
    out.seek(0)
    cols = ", ".join(TABLES[table]["columns"])
    cur.copy_expert(f"COPY stage_{table} ({cols}) FROM STDIN WITH (FORMAT csv, NULL '\\N')", out)


def stage_redshift(cur, table: str, key: str) -> None:
    """Cloud: COPY the Parquet object from S3 with the namespace IAM role."""
    uri = f"s3://{clients.lake_bucket()}/{key}"
    cur.execute(f"COPY stage_{table} FROM '{uri}' IAM_ROLE '{env('REDSHIFT_COPY_ROLE_ARN')}' FORMAT AS PARQUET")


def load(table: str, key: str, max_updated_at: str) -> dict:
    spec = TABLES[table]
    cols = ", ".join(spec["columns"])
    now = datetime.now(timezone.utc).replace(tzinfo=None)
    kind = env("WAREHOUSE_KIND", "postgres")
    with clients.warehouse_conn() as conn:
        cur = conn.cursor()
        ensure_tables(cur)
        cur.execute(f"CREATE TEMP TABLE stage_{table} ({spec['ddl']})")
        (stage_redshift if kind == "redshift" else stage_postgres)(cur, table, key)
        cur.execute(f"SELECT COUNT(*) FROM stage_{table}")
        staged = cur.fetchone()[0]
        cur.execute(f"DELETE FROM elt_raw.{table} USING stage_{table} WHERE elt_raw.{table}.{spec['key']} = stage_{table}.{spec['key']}")
        cur.execute(f"INSERT INTO elt_raw.{table} ({cols}, _loaded_at) SELECT {cols}, %s FROM stage_{table}", (now,))
        if staged:
            cur.execute("DELETE FROM ops.watermarks WHERE table_name = %s", (table,))
            cur.execute("INSERT INTO ops.watermarks VALUES (%s, %s)", (table, max_updated_at))
        conn.commit()
    metrics.gauge(f"rows_loaded.{table}", staged)
    print(f"load {table}: {staged} rows into elt_raw.{table} ({kind})")
    return {"table": table, "rows": staged}


def reconcile(table: str) -> int:
    """Compare row counts between the source and elt_raw.<table>; return the difference."""
    with clients.source_conn() as src:
        cur = src.cursor()
        cur.execute(f"SELECT COUNT(*) FROM dbo.[{TABLES[table]['source_table']}]")
        source_rows = cur.fetchone()[0]
    with clients.warehouse_conn() as wh:
        cur = wh.cursor()
        cur.execute(f"SELECT COUNT(*) FROM elt_raw.{table}")
        raw_rows = cur.fetchone()[0]
        wh.commit()
    diff = abs(source_rows - raw_rows)
    metrics.gauge(f"reconcile_diff.{table}", diff)
    print(f"reconcile {table}: source={source_rows} raw={raw_rows} diff={diff}")
    return diff


def freshness_lag_seconds(table: str) -> float:
    """Seconds since this table was last loaded (the source of the elt_freshness_lag alert)."""
    with clients.warehouse_conn() as wh:
        cur = wh.cursor()
        cur.execute(f"SELECT MAX(_loaded_at) FROM elt_raw.{table}")
        last = cur.fetchone()[0]
        wh.commit()
    lag = (datetime.now(timezone.utc).replace(tzinfo=None) - last).total_seconds() if last else 1e9
    metrics.gauge(f"freshness_lag_seconds.{table}", lag)
    return lag
