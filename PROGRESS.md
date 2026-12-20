# Progress

Started 2026-12-20. Baseline before the build: 45 GB free on C:, Docker had 3 images, 3 containers, 10 volumes, 0 B build cache and no kind clusters; Terraform plugin cache 2.2 GB, npm cache 1.6 GB, pip cache 147 MB.

Cloud window: 2026-12-20 08:05:38Z (first `terraform apply`) to 08:56:31Z (destroy finished): 51 minutes, under the 2 hour target. Cost estimate about USD 1 to 3.

## Phase 0: scaffold
- [x] Repo layout from SPECS section 4
- [x] README.md, PROGRESS.md, docs/DECISIONS.md, docs/AI_USAGE.md
- [x] .gitignore, .gitattributes, .env.example
- [x] CI workflow (.github/workflows/ci.yml)

## Phase 1: local
- [x] F1 Extract and load (row counts match source and raw)
- [x] F2 dbt transform and tests (`dbt build` green on both targets: local here, redshift in phase 2)
- [x] F3 Monitoring and alerts (forced failure fires the alert with the runbook URL)
- [x] F4 Incident drill and backfill (timeline with detect, fix, recover)
- [x] F5 Operations reporting (weekly report and postmortem)
- [x] tests/: pytest, dbt test output
- [x] logs/: extract, dbt-build, incident-drill, query-plans, weekly-report.md
- [x] screenshots: 01-airflow-dag, 02-grafana-elt, 03-alert-firing, 04-dbt-docs, 05-ci
- [x] CI green on main

## Phase 2: cloud (AWS)
- [x] Deploy with scripts/deploy.sh
- [x] DAG green on Redshift Serverless
- [x] Cloud incident drill
- [x] screenshots: 01-cloud-grafana-elt, 02-cloud-airflow-dag
- [x] logs: cloud-incident-drill.txt, redshift-sys-query.txt, resources.txt

## Phase 3: destroy
- [x] scripts/destroy.sh
- [x] scripts/verify-destroyed.sh exit 0

## Phase 4: write-up
- [x] docs/PORTFOLIO.md
- [x] README.md final, proof/README.md

## Requirement coverage matrix (SPECS section 2)
- [x] SQL: write, debug, optimise
- [x] Cloud data warehouse operations (Redshift)
- [x] Relational sources (SQL Server, RDS for SQL Server)
- [x] Monitoring and supporting scheduled ETL/ELT jobs
- [x] Incident and problem management
- [x] Root-cause analysis and preventative measures
- [x] Runbooks, knowledge articles, standards
- [x] Automation scripts and monitoring standards
- [x] Client-facing reporting
- [x] AI judgement and verification

## Log
- 2026-12-20: scaffold and local stack built; first green DAG run; `scripts/test-all.sh` 6/6 layers PASS locally (pytest 5 tests, DAG run, dbt build 19/19, SQL diagnostics, incident drill MTTR 115 s, ops report). CI green on `main` (lint and the full test job).
- 2026-12-20 cloud: first attempt failed in the load step because `RAW` is reserved in Redshift (schema renamed `elt_raw`), the host had no `python` (scripts now fall back to `python3`) and Grafana was bound to localhost (`BIND_ADDR`). After the fixes all cloud layers PASS: DAG green against RDS and Redshift Serverless, `dbt build` 19/19 on the Redshift target, cloud drill MTTR 77 s.
- 2026-12-20 destroy: `terraform destroy` 34 resources, a Redshift log group outside the state deleted by name (now in `destroy.sh`); re-run destroys 0; `verify-destroyed.sh` exit 0.
- Not captured: a cloud screenshot of the alert firing (the drill's alert evidence in the cloud is the webhook line in `logs/cloud-incident-drill.txt`).
