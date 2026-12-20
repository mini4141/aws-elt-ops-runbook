# AWS ELT Ops Runbook

[![ci](https://github.com/mini4141/aws-elt-ops-runbook/actions/workflows/ci.yml/badge.svg)](https://github.com/mini4141/aws-elt-ops-runbook/actions/workflows/ci.yml)

An operations kit for a team that runs someone else's data platform. A **SQL Server** source feeds an **Airflow** DAG that lands Parquet in **S3**, loads **Redshift Serverless** and runs **dbt** models, tests and source freshness. Airflow metrics flow through StatsD to Prometheus and **Grafana**, whose alert rules link to **runbooks**. The one behaviour it proves: a source schema change breaks the nightly load, the alert fires with the runbook link, the documented fix is applied, a backfill restores fresh, tested data, and the timeline gives an MTTR figure.

Everything runs locally with Docker (PostgreSQL stands in for Redshift, MinIO for S3) and in AWS with Terraform. Proof of both is in [`proof/`](proof/README.md); the write-up is [`docs/PORTFOLIO.md`](docs/PORTFOLIO.md).

## Architecture

```mermaid
flowchart LR
  SQ[(SQL Server)] -->|extract changed rows| AF[Airflow DAG]
  AF -->|Parquet| S3[(S3 landing)]
  S3 -->|COPY| RS[(Redshift Serverless)]
  AF -->|dbt build| RS
  AF -->|StatsD| SE[statsd exporter] --> PR[Prometheus] --> GF[Grafana]
  GF -->|alert with runbook link| OC[on-call]
  OC --> RB[runbooks]
```

| Local | AWS |
|---|---|
| SQL Server 2022 container | RDS for SQL Server Express |
| MinIO | S3 |
| PostgreSQL warehouse (dbt target `local`) | Redshift Serverless 8 RPU (dbt target `redshift`) |
| Docker Compose on this PC | the same Compose on one EC2 instance, reached through SSM |
| `.env` | Secrets Manager |

## Quickstart (Docker Desktop, Git Bash)

```bash
scripts/dev-up.sh          # build and start everything, seed 10,000 orders
scripts/test-all.sh        # pytest, DAG run, dbt build, SQL diagnostics, incident drill, report
scripts/dev-down.sh        # remove containers, networks and volumes
```

| Service | URL |
|---|---|
| Airflow | http://127.0.0.1:8081 (admin / `AIRFLOW_ADMIN_PASSWORD` in `.env`) |
| Grafana | http://127.0.0.1:3300 (dashboard "ELT operations", alert rules under Alerting) |
| MinIO console | http://127.0.0.1:9101 |

## Layout

```
airflow/   DAG, plugins (extract, load, metrics), column map, Dockerfile
dbt/       staging, intermediate and marts, tests, one adapter macro, profiles example
source/    SQL Server schema and seed, helper scripts for the source and the warehouse
observability/   Prometheus, StatsD mapping, Grafana dashboard, alert rules as code (alerts.yaml)
runbooks/  one runbook per alert      docs/  standards, postmortems, decisions, portfolio
sql/diagnostics/   T-SQL, PostgreSQL and Redshift diagnostics      tools/   report.py, alert sink, screenshots
infra/     Terraform (VPC, RDS, Redshift Serverless, S3, EC2, Secrets Manager, CloudWatch Logs)
scripts/   dev-up, test-all, incident-drill, capture-proof, deploy, destroy, verify-destroyed
```

## The incident drill

`scripts/incident-drill.sh` renames `dbo.orders.amount`, runs the DAG, waits for Grafana to fire `elt_task_failed` (checking the alert links `runbooks/schema-drift.md`), applies the runbook fix (`scripts/apply-column-map.sh orders amount total_amount`), backfills the interval with `airflow dags backfill` and waits for the alert to resolve. It writes a timestamped timeline and the MTTR, then `tools/report.py` renders the postmortem in `docs/postmortems/`.

## Cloud: deploy and destroy

Needs the AWS profile `deployer` (region `ap-southeast-2`). Everything comes from `infra/`; nothing is created by hand.

```bash
scripts/deploy.sh                      # terraform apply, upload the code, start Airflow on EC2, seed RDS
scripts/cloud-run.sh 'docker compose exec -T airflow-scheduler airflow dags trigger orders_elt'
scripts/destroy.sh                     # pause the DAG, empty S3, terraform destroy
scripts/verify-destroyed.sh            # exits non-zero if anything billable is left
```

Cost for a 2-hour showcase is a few US dollars (Redshift Serverless bills only while queries run; RDS Express and one t3.medium bill by the hour). Airflow and Grafana are reachable only from the deployer's IP; the databases are private and there is no SSH.

## More

[`proof/README.md`](proof/README.md) lists every artifact. [`docs/standards.md`](docs/standards.md), [`runbooks/`](runbooks/), [`docs/DECISIONS.md`](docs/DECISIONS.md), [`docs/AI_USAGE.md`](docs/AI_USAGE.md).
