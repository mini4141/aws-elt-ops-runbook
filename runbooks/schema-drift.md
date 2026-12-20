# Runbook: schema drift in the source (`elt_task_failed`, task `check_schema` or `extract_*`)

**Severity:** page. **Owner:** data platform on-call. **Target:** recover within 15 minutes.

## Symptom
Grafana fires `elt_task_failed` for `check_schema` (or an `extract_*` task). The Airflow log says
`Source schema drift: dbo.orders: missing ['amount'], unmapped source columns ['total_amount']`.
Nothing is loaded while the DAG is red, so `elt_freshness_lag` will follow after 2 hours.

## Diagnose
1. Open the failed run in Airflow and read the `check_schema` log. It lists the column the pipeline expects and the new, unmapped source columns.
2. Confirm in the source: `sql/diagnostics/sqlserver-columns.sql`.
3. Decide: rename (new name holds the same data) or removal (data is gone). A removal is not a mapping fix: stop and tell the client.

## Fix (rename)
1. Update the mapping: `scripts/apply-column-map.sh orders amount total_amount`
   (edits `airflow/config/column_map.yaml`; the warehouse column keeps its name, so dbt models do not change).
2. Clear the failed run or backfill the missed interval (the watermark makes this cheap):
   `airflow dags backfill --reset-dagruns -y -s <start of failed interval> -e <now> orders_elt`
3. Check `dbt_test` and `dbt_freshness` are green and the alert resolved.

## Verify
- `reconcile` shows row counts equal between source and `elt_raw.*`.
- Grafana `ELT operations`: task failed = 0, freshness lag below 1 hour.

## Prevent
- `check_schema` runs before every extract so a drift fails fast with a clear message.
- Ask the client team to announce column changes; add the change to `docs/standards.md` change calendar.
- Write a postmortem (`docs/postmortems/TEMPLATE.md`).
