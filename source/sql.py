"""Run one T-SQL statement against the source (used by the drill and the runbooks)."""
from __future__ import annotations

import os
import sys

import pymssql


def main() -> None:
    e = os.environ
    conn = pymssql.connect(server=e["SOURCE_HOST"], port=e["SOURCE_PORT"], user=e["SOURCE_USER"],
                           password=e["SOURCE_PASSWORD"], database=e["SOURCE_DB"], autocommit=True, login_timeout=60)
    cur = conn.cursor()
    cur.execute(sys.argv[1])
    if cur.description:
        for row in cur.fetchall():
            print(*row, sep="\t")


if __name__ == "__main__":
    main()
