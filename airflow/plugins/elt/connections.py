"""Create the Airflow connections from environment variables (run by airflow-init, never by hand)."""
from __future__ import annotations

import json
import os

from airflow.models import Connection
from airflow.settings import Session


def upsert(session, conn: Connection) -> None:
    session.query(Connection).filter(Connection.conn_id == conn.conn_id).delete()
    session.add(conn)


def main() -> None:
    e = os.environ
    session = Session()
    upsert(session, Connection(
        conn_id="mssql_source", conn_type="mssql", host=e["SOURCE_HOST"], port=int(e["SOURCE_PORT"]),
        login=e["SOURCE_USER"], password=e["SOURCE_PASSWORD"], schema=e["SOURCE_DB"]))
    upsert(session, Connection(
        conn_id="warehouse", conn_type="postgres", host=e["WAREHOUSE_HOST"], port=int(e["WAREHOUSE_PORT"]),
        login=e["WAREHOUSE_USER"], password=e["WAREHOUSE_PASSWORD"], schema=e["WAREHOUSE_DB"]))
    extra = {"region_name": e.get("AWS_REGION", "ap-southeast-2")}
    if e.get("LAKE_ENDPOINT"):
        extra["endpoint_url"] = e["LAKE_ENDPOINT"]
    upsert(session, Connection(
        conn_id="lake", conn_type="aws", login=e.get("LAKE_ACCESS_KEY") or None,
        password=e.get("LAKE_SECRET_KEY") or None, extra=json.dumps(extra)))
    session.commit()
    print("connections ready: mssql_source, warehouse, lake")


if __name__ == "__main__":
    main()
