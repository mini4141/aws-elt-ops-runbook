# Progress

Started 2026-12-20. Baseline before the build: 45 GB free on C:, Docker had 3 images, 3 containers, 10 volumes, 0 B build cache and no kind clusters; Terraform plugin cache 2.2 GB, npm cache 1.6 GB, pip cache 147 MB.

Cloud window: not started.

## Phase 0: scaffold
- [x] Repo layout from SPECS section 4
- [x] README.md, PROGRESS.md, docs/DECISIONS.md, docs/AI_USAGE.md
- [x] .gitignore, .gitattributes, .env.example
- [x] CI workflow (.github/workflows/ci.yml)

## Phase 1: local
- [ ] F1 Extract and load (row counts match source and raw)
- [ ] F2 dbt transform and tests (`dbt build` green on both targets: local here, redshift in phase 2)
- [ ] F3 Monitoring and alerts (forced failure fires the alert with the runbook URL)
- [ ] F4 Incident drill and backfill (timeline with detect, fix, recover)
- [ ] F5 Operations reporting (weekly report and postmortem)
- [ ] tests/: pytest, dbt test output
- [ ] logs/: extract, dbt-build, incident-drill, query-plans, weekly-report.md
- [ ] screenshots: 01-airflow-dag, 02-grafana-elt, 03-alert-firing, 04-dbt-docs, 05-ci
- [ ] CI green on main

## Phase 2: cloud (AWS)
- [ ] Deploy with scripts/deploy.sh
- [ ] DAG green on Redshift Serverless
- [ ] Cloud incident drill
- [ ] screenshots: 01-cloud-grafana-elt, 02-cloud-airflow-dag
- [ ] logs: cloud-incident-drill.txt, redshift-sys-query.txt, resources.txt

## Phase 3: destroy
- [ ] scripts/destroy.sh
- [ ] scripts/verify-destroyed.sh exit 0

## Phase 4: write-up
- [ ] docs/PORTFOLIO.md
- [ ] README.md final, proof/README.md

## Requirement coverage matrix (SPECS section 2)
- [ ] SQL: write, debug, optimise
- [ ] Cloud data warehouse operations (Redshift)
- [ ] Relational sources (SQL Server, RDS for SQL Server)
- [ ] Monitoring and supporting scheduled ETL/ELT jobs
- [ ] Incident and problem management
- [ ] Root-cause analysis and preventative measures
- [ ] Runbooks, knowledge articles, standards
- [ ] Automation scripts and monitoring standards
- [ ] Client-facing reporting
- [ ] AI judgement and verification

## Log
- 2026-12-20: scaffold and local stack built; first green DAG run; incident drill passes locally (MTTR 149 s).
