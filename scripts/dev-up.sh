#!/usr/bin/env bash
# Start the whole local stack and seed the source. Idempotent.
source "$(dirname "$0")/_lib.sh"
load_env
[ -f dbt/profiles.yml ] || cp dbt/profiles.yml.example dbt/profiles.yml
dc --profile local up -d --build
echo "waiting for Airflow..."
wait_for 300 "airflow webserver" curl -fs "http://127.0.0.1:${PORT_AIRFLOW}/health"
wait_for 120 "scheduler" dc exec -T airflow-scheduler airflow jobs check --job-type SchedulerJob --local
wait_for 60 "minio bucket" dc exec -T airflow-scheduler python -c "
import boto3,os
s=boto3.client('s3',endpoint_url=os.environ['LAKE_ENDPOINT'],aws_access_key_id=os.environ['LAKE_ACCESS_KEY'],aws_secret_access_key=os.environ['LAKE_SECRET_KEY'])
try: s.create_bucket(Bucket=os.environ['LAKE_BUCKET'])
except s.exceptions.BucketAlreadyOwnedByYou: pass
"
"$ROOT/scripts/seed.sh"
dc exec -T airflow-scheduler airflow dags unpause orders_elt
echo "Airflow  http://127.0.0.1:${PORT_AIRFLOW}   Grafana http://127.0.0.1:${PORT_GRAFANA}   MinIO http://127.0.0.1:${PORT_MINIO_CONSOLE}"
