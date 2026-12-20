# Operating standards

Short rules the on-call team follows. They apply to every pipeline this kit runs.

## Alerts
- Every alert rule lives in `observability/alerts.yaml` (code review, no console edits) and carries a `runbook_url` annotation.
- Severity `page` means a human acts now; `ticket` means within the working day.
- An alert without a runbook is a bug: add the runbook in the same pull request.

## Runbooks
- One file per alert in `runbooks/`: symptom, diagnose, fix, verify, prevent.
- A runbook step is a command or a link, never "check the system".

## Pipelines
- Jobs are idempotent: a re-run or a backfill must give the same result. Loads upsert by key and use a watermark.
- Each extract runs a schema check first and fails with the fix hint.
- Row counts are reconciled between source and warehouse on every run.
- Source freshness thresholds: warn after 90 minutes, error after 3 hours (hourly DAG).

## Incidents
- Record a timeline (detect, fix, recover) while it happens: `scripts/incident-drill.sh` shows the format.
- Postmortems are blameless, written within 3 working days, and each action has an owner.

## Changes
- Column changes in client sources are announced before they happen; the mapping change is a pull request to `airflow/config/column_map.yaml`.
- Warehouse SQL differences between PostgreSQL and Redshift live in one dbt macro (`dbt/macros/days_since.sql`).
