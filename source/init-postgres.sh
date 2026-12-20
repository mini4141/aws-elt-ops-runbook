#!/bin/bash
# Creates the Airflow metadata database next to the warehouse database.
set -e
psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" <<SQL
CREATE DATABASE airflow;
SQL
