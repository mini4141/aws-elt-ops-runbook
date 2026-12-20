"""Table definitions and the column map shared by the DAG, the tests and the drill."""
from __future__ import annotations

import os
from pathlib import Path

import pyarrow as pa
import yaml

COLUMN_MAP_PATH = Path(os.environ.get("COLUMN_MAP_PATH", "/opt/airflow/config/column_map.yaml"))

# Logical schema of what the warehouse expects. The source column behind each logical
# name comes from column_map.yaml, so a source rename is fixed by editing one file.
TABLES: dict[str, dict] = {
    "orders": {
        "source_table": "orders",
        "key": "id",
        "columns": {
            "id": pa.int32(),
            "customer_id": pa.int32(),
            "amount": pa.decimal128(12, 2),
            "status": pa.string(),
            "updated_at": pa.timestamp("us"),
        },
        "ddl": "id integer, customer_id integer, amount decimal(12,2), status varchar(20), updated_at timestamp",
    },
    "customers": {
        "source_table": "customers",
        "key": "id",
        "columns": {
            "id": pa.int32(),
            "name": pa.string(),
            "country": pa.string(),
            "updated_at": pa.timestamp("us"),
        },
        "ddl": "id integer, name varchar(100), country varchar(2), updated_at timestamp",
    },
}


def load_column_map(path: Path | None = None) -> dict[str, dict[str, str]]:
    """Return {table: {logical_column: source_column}}."""
    data = yaml.safe_load((path or COLUMN_MAP_PATH).read_text(encoding="utf-8"))
    for table, spec in TABLES.items():
        mapping = data.get(table, {})
        for col in spec["columns"]:
            mapping.setdefault(col, col)
        data[table] = mapping
    return data


def env(name: str, default: str | None = None) -> str:
    value = os.environ.get(name, default)
    if value is None:
        raise KeyError(f"missing environment variable {name}")
    return value
