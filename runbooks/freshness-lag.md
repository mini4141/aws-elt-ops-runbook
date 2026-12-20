# Runbook: data is stale (`elt_freshness_lag`)

**Severity:** ticket (page when a client report is due within the hour).

## Diagnose
1. Is the DAG running? Airflow UI: paused DAG, a stuck run, or a dead scheduler (`airflow jobs check`).
2. Is the last run red? Follow `runbooks/task-failed.md`.
3. Is the run green but nothing new? The source stopped changing: ask the client application team. `sql/diagnostics/sqlserver-changes.sql` shows the newest `updated_at`.

## Fix
Unpause or restart the scheduler, trigger a run, then backfill any missed interval.

## Verify
`elt_freshness_lag_seconds` drops below 3600 and `dbt source freshness` passes.
