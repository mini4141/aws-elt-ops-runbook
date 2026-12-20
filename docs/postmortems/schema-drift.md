# Postmortem: Source schema drift stopped the nightly load (incident drill)

**Date:** 2026-12-20 | **Severity:** SEV3 (drill, no client data lost) | **Status:** Resolved

## Summary
The source team renamed `dbo.orders.amount` to `total_amount`. The schema check failed the `orders_elt` run before any data moved, Grafana paged the on-call with a link to the runbook, the column map was updated and the missed interval was backfilled.

## Impact
No load ran between the break and the recovery. Warehouse data stayed consistent (no partial load) and became stale for the length of the MTTR.

## Timeline (UTC)
- 2026-12-20T08:38:50Z: source column renamed
- 2026-12-20T08:39:19Z: alert `elt_task_failed` fired, runbook https://github.com/mini4141/aws-elt-ops-runbook/blob/main/runbooks/schema-drift.md
- 2026-12-20T08:39:38Z: column map updated (`orders.amount -> total_amount`)
- 2026-12-20T08:40:45Z: backfill `backfill__2026-12-20T08:00:00+00:00` green, dbt tests and source freshness pass, alert resolved

## Detection and response
- Time to detect: 29 s
- Time to fix: 19 s
- Time to recover (MTTR): 1 min 55 s

## Root cause
A source change without notice. The pipeline read columns by name, so the rename broke the extract query. The schema check turned a late, confusing SQL error into a clear failure with the fix hint.

## What went well
- The schema check failed before any load.
- The alert carried the runbook link.
- The backfill was cheap because loads use a watermark and upsert by key.

## What did not
- Nobody told the data team about the change.
- The fix was a manual edit of the column map.

## Actions
- [ ] Add the client change calendar to `docs/standards.md` (owner: delivery lead)
- [ ] Run the schema check on a 15-minute schedule, not only with the hourly DAG (owner: data platform)
- [ ] Review the column map in pull requests (owner: data platform)
