#!/usr/bin/env bash
# (Re)create the SQL Server source database and load 1,000 customers and 10,000 orders.
source "$(dirname "$0")/_lib.sh"
load_env
wait_for 180 "sqlserver" dc exec -T sqlserver /opt/mssql-tools18/bin/sqlcmd -C -S localhost -U sa -P "$MSSQL_SA_PASSWORD" -Q "SELECT 1" -b
dc exec -T airflow-scheduler python /opt/airflow/source/seed.py
