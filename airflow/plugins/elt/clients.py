"""Connections to the source, the lake and the warehouse (created by connections.py)."""
from __future__ import annotations

import boto3
import psycopg2
import pymssql
from airflow.hooks.base import BaseHook

from elt.settings import env


def source_conn():
    c = BaseHook.get_connection("mssql_source")
    return pymssql.connect(
        server=c.host, port=str(c.port), user=c.login, password=c.password, database=c.schema, login_timeout=30
    )


def warehouse_conn():
    c = BaseHook.get_connection("warehouse")
    conn = psycopg2.connect(host=c.host, port=c.port, user=c.login, password=c.password, dbname=c.schema, connect_timeout=30)
    conn.autocommit = False
    return conn


def lake_client():
    c = BaseHook.get_connection("lake")
    extra = c.extra_dejson
    kwargs = {"region_name": extra.get("region_name")}
    if extra.get("endpoint_url"):
        kwargs["endpoint_url"] = extra["endpoint_url"]
    if c.login:
        kwargs["aws_access_key_id"] = c.login
        kwargs["aws_secret_access_key"] = c.password
    return boto3.client("s3", **kwargs)


def lake_bucket() -> str:
    return env("LAKE_BUCKET")
