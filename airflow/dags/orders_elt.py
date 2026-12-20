"""Hourly ELT: SQL Server -> Parquet in the lake -> warehouse raw -> dbt build, tests, source freshness."""
from __future__ import annotations

from datetime import datetime, timedelta

from airflow.decorators import dag, task
from airflow.exceptions import AirflowFailException
from airflow.operators.bash import BashOperator

from elt import extract as ex
from elt import load as ld
from elt import metrics
from elt.settings import TABLES

DBT = "/home/airflow/dbt-venv/bin/dbt"
DBT_ENV = {
    "BACKFILL_FROM": "{{ data_interval_start.strftime('%Y-%m-%d %H:%M:%S') if dag_run.run_type == 'backfill' else '' }}",
}
DBT_CMD = f"cd $DBT_PROJECT_DIR && {DBT} "

default_args = {
    "owner": "data-platform",
    "retries": 1,
    "retry_delay": timedelta(seconds=20),
    "on_failure_callback": metrics.task_failed,
    "on_success_callback": metrics.task_ok,
}


@dag(
    dag_id="orders_elt",
    schedule="@hourly",
    start_date=datetime(2026, 1, 1),
    catchup=False,
    max_active_runs=1,
    default_args=default_args,
    tags=["elt", "orders"],
    doc_md="Runbooks: runbooks/schema-drift.md, runbooks/task-failed.md, runbooks/freshness-lag.md",
)
def orders_elt():
    @task(retries=0)
    def check_schema():
        ex.check_schema()

    def make_extract(table: str):
        @task(task_id=f"extract_{table}")
        def _extract(run_id=None):
            return ex.extract(table, run_id)
        return _extract

    def make_load(table: str):
        @task(task_id=f"load_{table}")
        def _load(meta: dict):
            return ld.load(table, meta["key"], meta["max_updated_at"])
        return _load

    @task
    def reconcile():
        diffs = {t: ld.reconcile(t) for t in TABLES}
        bad = {t: d for t, d in diffs.items() if d}
        if bad:
            raise AirflowFailException(f"row counts differ between source and raw: {bad}")

    @task
    def freshness_metric():
        return {t: ld.freshness_lag_seconds(t) for t in TABLES}

    dbt_run = BashOperator(task_id="dbt_run", bash_command=DBT_CMD + "run --target ${DBT_TARGET:-local}", env=DBT_ENV, append_env=True)
    dbt_test = BashOperator(task_id="dbt_test", bash_command=DBT_CMD + "test --target ${DBT_TARGET:-local}", env=DBT_ENV, append_env=True)
    dbt_freshness = BashOperator(task_id="dbt_freshness", bash_command=DBT_CMD + "source freshness --target ${DBT_TARGET:-local}", env=DBT_ENV, append_env=True)

    check = check_schema()
    loads = []
    for table in TABLES:
        meta = make_extract(table)()
        check >> meta
        loads.append(make_load(table)(meta))
    rec = reconcile()
    loads >> rec
    rec >> freshness_metric() >> dbt_run >> [dbt_test, dbt_freshness]


orders_elt()
