# Proof index

Each artifact on one line, with what it proves. Account ids and the deployer IP are redacted in cloud proof.

## Phase 1: local (Docker Compose: SQL Server, MinIO, PostgreSQL, Airflow, StatsD exporter, Prometheus, Grafana)

| Artifact | Proves |
|---|---|
| [tests/pytest-junit.xml](phase1-local/tests/pytest-junit.xml) | pytest: DAG imports and structure, extract watermark and column-map logic (5 tests) |
| [tests/dbt-run_results.json](phase1-local/tests/dbt-run_results.json) | `dbt build` results: 19 models and tests pass on the local target |
| [tests/layer-*.log](phase1-local/tests/) | output of every layer of `scripts/test-all.sh` (DAG run, dbt, SQL diagnostics, incident drill, report) |
| [logs/extract.txt](phase1-local/logs/extract.txt) | first full load of 10,000 orders and 1,000 customers, then an incremental run; row counts match source and warehouse |
| [logs/dbt-build.txt](phase1-local/logs/dbt-build.txt) | `dbt build`, source freshness and docs generation on PostgreSQL |
| [logs/incident-drill.txt](phase1-local/logs/incident-drill.txt) | the drill: column renamed, run fails, alert fires with the runbook link, fix, backfill, alert resolves; timeline and MTTR |
| [logs/query-plans.txt](phase1-local/logs/query-plans.txt) | diagnostics queries on SQL Server and the warehouse, plus EXPLAIN ANALYZE of mart queries |
| [logs/weekly-report.md](phase1-local/logs/weekly-report.md) | client-facing weekly report generated from the Airflow run history |
| [dbt-docs/](phase1-local/dbt-docs/) | generated dbt docs site (manifest, catalog, index) |
| [screenshots/01-airflow-dag.png](phase1-local/screenshots/01-airflow-dag.png) | the DAG graph with a green run and the run history |
| [screenshots/02-grafana-elt.png](phase1-local/screenshots/02-grafana-elt.png) | dashboard: task failed, rows loaded, freshness lag, run duration, row difference |
| [screenshots/03-alert-firing.png](phase1-local/screenshots/03-alert-firing.png) | `elt_task_failed` firing in Grafana during the drill |
| [screenshots/04-dbt-docs.png](phase1-local/screenshots/04-dbt-docs.png) | dbt docs page of the incremental `fct_orders` model |
| [screenshots/05-ci.png](phase1-local/screenshots/05-ci.png) | GitHub Actions run (lint and the full cloud-free test suite) green on `main` |

## Phase 2: cloud (AWS ap-southeast-2: RDS for SQL Server Express, S3, Redshift Serverless, EC2, Secrets Manager, CloudWatch Logs)

| Artifact | Proves |
|---|---|
| [resources.txt](phase2-cloud/resources.txt) | the deployed resources (Terraform outputs, describe calls, tagging API) |
| [tests/cloud-test-summary.txt](phase2-cloud/tests/cloud-test-summary.txt), [tests/layer-*.log](phase2-cloud/tests/) | the same test layers run against the cloud stack: all pass |
| [logs/cloud-extract.txt](phase2-cloud/logs/cloud-extract.txt) | extract and load to Redshift, row counts match |
| [logs/cloud-dbt-build.txt](phase2-cloud/logs/cloud-dbt-build.txt) | `dbt build` on the Redshift target: 19 of 19 pass |
| [logs/cloud-incident-drill.txt](phase2-cloud/logs/cloud-incident-drill.txt) | the incident drill against RDS and Redshift, with the alert and runbook link |
| [logs/redshift-sys-query.txt](phase2-cloud/logs/redshift-sys-query.txt) | Redshift SYS views: COPY history, query history, table design |
| [logs/cloud-weekly-report.md](phase2-cloud/logs/cloud-weekly-report.md) | weekly report from the cloud Airflow history (includes the failed first attempts) |
| [screenshots/01-cloud-grafana-elt.png](phase2-cloud/screenshots/01-cloud-grafana-elt.png) | the dashboard on the cloud stack |
| [screenshots/02-cloud-airflow-dag.png](phase2-cloud/screenshots/02-cloud-airflow-dag.png) | the DAG on EC2 with a green run against Redshift |

## Phase 3: destroy

| Artifact | Proves |
|---|---|
| [phase3-destroy/verify-destroyed.txt](phase3-destroy/verify-destroyed.txt) | nothing billable tagged or named for the project remains in AWS |
