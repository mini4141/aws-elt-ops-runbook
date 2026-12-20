"""Create the source database and load the demo data. Runs inside the Airflow image."""
from __future__ import annotations

import os
import re
from pathlib import Path

import pymssql

SQL_DIR = Path(__file__).parent


def run_script(conn, path: Path) -> None:
    for batch in re.split(r"^\s*GO\s*$", path.read_text(encoding="utf-8"), flags=re.M | re.I):
        if batch.strip():
            conn.cursor().execute(batch)


def main() -> None:
    e = os.environ
    db = e["SOURCE_DB"]
    master = pymssql.connect(server=e["SOURCE_HOST"], port=e["SOURCE_PORT"], user=e["SOURCE_USER"],
                             password=e["SOURCE_PASSWORD"], database="master", autocommit=True, login_timeout=60)
    master.cursor().execute(f"IF DB_ID('{db}') IS NULL CREATE DATABASE [{db}]")
    master.close()
    conn = pymssql.connect(server=e["SOURCE_HOST"], port=e["SOURCE_PORT"], user=e["SOURCE_USER"],
                           password=e["SOURCE_PASSWORD"], database=db, autocommit=True, login_timeout=60)
    for script in sorted(SQL_DIR.glob("0*.sql")):
        run_script(conn, script)
    cur = conn.cursor()
    cur.execute("SELECT (SELECT COUNT(*) FROM dbo.customers), (SELECT COUNT(*) FROM dbo.orders)")
    print("seeded customers/orders:", cur.fetchone())


if __name__ == "__main__":
    main()
