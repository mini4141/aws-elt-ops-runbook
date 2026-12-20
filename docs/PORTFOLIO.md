# AWS ELT Ops Runbook: operating someone else's data platform

## The problem

Data platforms fail at night, in a pipeline someone else built. The on-call engineer needs three things: to know quickly that a load broke, to find the cause without reading code, and to recover without losing or duplicating data. This project is a small, complete data platform built around exactly that job: a SQL Server source, an Airflow-orchestrated ELT into a cloud data warehouse (Redshift Serverless), dbt models with tests and source freshness, Grafana alerts that link to runbooks, and the paperwork a consulting team owes its client (postmortem, weekly operations report, standards).

The one provable behaviour is an **incident drill**. The source team renames a column. The next load fails before any data moves, Grafana pages the on-call with a link to the runbook, the documented fix is applied, a backfill restores the missed interval, and dbt tests plus freshness pass again. The drill writes a timestamped timeline and an MTTR figure. It ran on the PC (Docker) and in AWS.

## Architecture

```mermaid
flowchart LR
  SQ[(SQL Server<br/>RDS Express in AWS)] -->|extract changed rows| AF[Airflow DAG orders_elt]
  AF -->|Parquet| S3[(S3 landing<br/>MinIO locally)]
  S3 -->|COPY| RS[(Redshift Serverless<br/>PostgreSQL locally)]
  AF -->|dbt build, test, freshness| RS
  AF -->|StatsD| SE[statsd exporter] --> PR[Prometheus] --> GF[Grafana alert rules as code]
  GF -->|webhook with runbook link| OC[on-call]
  OC --> RB[runbooks/]
  AF -.->|run history| RP[tools/report.py: weekly report, postmortem]
```

The DAG runs hourly: `check_schema`, `extract_*` (watermark, Parquet), `load_*` (upsert by key), `reconcile` (row counts source vs warehouse), `freshness_metric`, `dbt_run`, then `dbt_test` and `dbt_freshness`. Everything is idempotent, so a re-run or a backfill gives the same result.

## What it covers

| Requirement | Where it is in the project | Proof |
|---|---|---|
| SQL: write, debug, optimise | dbt models (staging, intermediate, incremental fact, mart), T-SQL / PostgreSQL / Redshift diagnostics in `sql/diagnostics/`, EXPLAIN plans | [query-plans.txt](../proof/phase1-local/logs/query-plans.txt), [redshift-sys-query.txt](../proof/phase2-cloud/logs/redshift-sys-query.txt) |
| Cloud data warehouse operations (Redshift) | Redshift Serverless (8 RPU, private), `COPY` from S3, SYS views for load history and table design | [redshift-sys-query.txt](../proof/phase2-cloud/logs/redshift-sys-query.txt) |
| Relational sources (SQL Server) | SQL Server 2022 container, RDS for SQL Server Express, seeded customers and orders | [extract.txt](../proof/phase1-local/logs/extract.txt) |
| Monitoring and supporting scheduled ETL/ELT jobs | Airflow, StatsD to Prometheus, Grafana dashboard `ELT operations` | ![Grafana](../proof/phase1-local/screenshots/02-grafana-elt.png) |
| Incident and problem management | alert, runbook, drill, backfill, postmortem | [incident-drill.txt](../proof/phase1-local/logs/incident-drill.txt), [schema-drift.md](postmortems/schema-drift.md) |
| Root-cause analysis and preventative measures | blameless postmortem with actions; `check_schema` turns a late SQL error into an early, explained failure | [schema-drift.md](postmortems/schema-drift.md) |
| Runbooks, knowledge articles, standards | one runbook per alert, operating standards | [runbooks/](../runbooks/), [standards.md](standards.md) |
| Automation scripts and monitoring standards | one command per job in `scripts/`; alert rules in `observability/alerts.yaml` | [alerts.yaml](../observability/alerts.yaml) |
| Client-facing reporting | weekly operations report generated from the Airflow run history | [weekly-report.md](../proof/phase1-local/logs/weekly-report.md) |
| AI judgement and verification | what was generated, how it was checked | [AI_USAGE.md](AI_USAGE.md) |

Stack: Python 3.12, SQL (T-SQL, PostgreSQL, Redshift), Bash, Apache Airflow 2.10, dbt Core 1.9 (postgres and redshift adapters), SQL Server 2022 and RDS for SQL Server Express, Redshift Serverless, S3 and MinIO, pyarrow, Prometheus, StatsD exporter, Grafana 11, Docker Compose, Terraform, GitHub Actions, CloudWatch Logs, Secrets Manager, IAM, EC2 with SSM (no SSH).

## Key screenshots

The DAG, one green run (local, and the same DAG in AWS):

![Airflow DAG locally](../proof/phase1-local/screenshots/01-airflow-dag.png)
![Airflow DAG in AWS](../proof/phase2-cloud/screenshots/02-cloud-airflow-dag.png)

The dashboard, including the incident (failed task and recovery) and rows loaded:

![Grafana locally](../proof/phase1-local/screenshots/02-grafana-elt.png)
![Grafana in AWS](../proof/phase2-cloud/screenshots/01-cloud-grafana-elt.png)

The alert firing during the drill (`elt_task_failed` for `check_schema`, linked to `runbooks/schema-drift.md`):

![Alert firing](../proof/phase1-local/screenshots/03-alert-firing.png)

dbt docs for the incremental fact model, and CI:

![dbt docs](../proof/phase1-local/screenshots/04-dbt-docs.png)
![CI](../proof/phase1-local/screenshots/05-ci.png)

## Results

| | Local (Docker) | AWS (ap-southeast-2) |
|---|---|---|
| Data | 1,000 customers, 10,000 orders | same, in RDS for SQL Server and Redshift Serverless |
| Row counts source vs warehouse | equal (`reconcile` task) | equal |
| `dbt build` | 19 of 19 pass | 19 of 19 pass (Redshift target) |
| Incident drill: time to detect | 29 s | 28 s |
| Incident drill: MTTR (break to recovered) | 115 s | 77 s |

The fix step in the drill is scripted (`scripts/apply-column-map.sh`), so detect-to-fix is close to zero. The MTTR shown is the floor of the process: the time a person needs to read the alert and decide comes on top. Alert delivery went through a webhook receiver (`tools/alert_sink.py`) instead of a real paging service.

## What was hard

- **One dbt project, two warehouses.** PostgreSQL stands in for Redshift locally, and adapter-specific SQL is limited to one macro (`days_since`). The landing schema is called `elt_raw` because `RAW` is a reserved word in Redshift: `CREATE SCHEMA raw` failed in the cloud and not on PostgreSQL. This is the kind of difference the local stand-in cannot show.
- **Alerts that resolve.** Alerting on `increase()` of Airflow's finish counters misses the first failure and never resolves. Task callbacks now set a gauge per task (1 on failure, 0 on the next success), so the alert fires on the first failure and clears when the backfill succeeds.
- **Grafana templates.** Alert-rule files do not expand environment variables, and `$labels` must stay literal. The runbook link is built inside the annotation template, with a branch that sends extract and schema failures to the schema-drift runbook.
- **Images that disappeared.** The upstream MinIO image no longer pulls from Docker Hub or Quay. The Chainguard build is used, pinned by digest (`docs/DECISIONS.md`).
- **Failed attempts stay in the history.** The cloud Airflow history and the cloud weekly report include the failed runs from the first attempts (the `RAW` keyword, a missing `python` on the host, Grafana bound to localhost). The report counts them, as it should.
- **No Snowflake here.** Redshift Serverless is the cloud data warehouse; the jobs and runbooks apply to either.

## Cloud cost

About USD 1 to 3 for a window of roughly an hour (cloud window recorded in `PROGRESS.md`): RDS for SQL Server Express `db.t3.small`, one `t3.medium` for Airflow, Redshift Serverless at the 8 RPU base (billed only while queries run), one S3 bucket, 1-day log retention. No NAT gateway, no multi-AZ, databases private, no SSH. Everything was destroyed with `scripts/destroy.sh` and `scripts/verify-destroyed.sh` confirmed nothing billable remained ([verify-destroyed.txt](../proof/phase3-destroy/verify-destroyed.txt)).

## How to reproduce

```bash
git clone https://github.com/mini4141/aws-elt-ops-runbook && cd aws-elt-ops-runbook
scripts/dev-up.sh && scripts/test-all.sh        # local: Docker Desktop, about 10 minutes
scripts/deploy.sh && scripts/cloud-proof.sh     # AWS: needs the profile "deployer"
scripts/destroy.sh && scripts/verify-destroyed.sh
```
