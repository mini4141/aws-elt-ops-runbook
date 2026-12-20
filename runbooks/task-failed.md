# Runbook: a task failed (`elt_task_failed`)

**Severity:** page. Use this when the failed task is not `check_schema` or `extract_*` (those have `schema-drift.md`).

## Diagnose
1. Airflow UI, DAG `orders_elt`, failed task, Logs. The first error line is almost always the cause.
2. Match it:

| Task | Typical cause | First check |
|---|---|---|
| `load_*` | warehouse unreachable, COPY error, disk full | `sql/diagnostics/redshift-load-errors.sql` (cloud) or the Postgres log |
| `reconcile` | rows deleted in the source or a partial load | compare `SELECT COUNT(*)` on both sides, then re-run the load |
| `dbt_run` | model SQL error or lock | `dbt_run` log, then `sql/diagnostics/warehouse-activity.sql` |
| `dbt_test` | bad data upstream | the failing test name in the log, query the failing rows |
| `dbt_freshness` | source stopped loading | `runbooks/freshness-lag.md` |

## Fix
1. Fix the cause, then clear the failed task in Airflow (it retries from that task).
2. If several intervals were missed: `airflow dags backfill --reset-dagruns -y -s <start> -e <end> orders_elt`.

## Verify
`elt_task_failed` returns to 0 and the next scheduled run is green.
