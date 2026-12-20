# Weekly operations report: DAG `orders_elt`
Period: last 7 days, generated 2026-12-20 08:00 UTC from the Airflow metadata database.

| Metric | Value |
|---|---|
| Runs | 15 |
| Successful | 11 |
| Failed | 4 |
| Success rate | 73% |
| Average successful run | 44 s |
| MTTR (failed run to next green run) | 3 min 56 s |
| Data freshness now | 45 s since the last load |

## Failures by task

- `check_schema`: 4

## Notes

- Every failure has a runbook link in its alert (`observability/alerts.yaml`).
- Open actions are tracked in the postmortems under `docs/postmortems/`.

