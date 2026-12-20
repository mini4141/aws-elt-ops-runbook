"""Run one SQL statement against the warehouse (PostgreSQL locally, Redshift in the cloud)."""
from __future__ import annotations

import os
import sys

import psycopg2


def main() -> None:
    e = os.environ
    conn = psycopg2.connect(host=e["WAREHOUSE_HOST"], port=e["WAREHOUSE_PORT"], user=e["WAREHOUSE_USER"],
                            password=e["WAREHOUSE_PASSWORD"], dbname=e["WAREHOUSE_DB"], connect_timeout=30)
    conn.autocommit = True
    cur = conn.cursor()
    cur.execute(sys.argv[1])
    if cur.description:
        print(*[d[0] for d in cur.description], sep="\t")
        for row in cur.fetchall():
            print(*row, sep="\t")


if __name__ == "__main__":
    main()
