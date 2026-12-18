# SPECS.md: AWS ELT Ops Runbook

## 1. Summary

An operations kit for a consulting team that runs a client's data platform. A **SQL Server** database holds orders and customers. An **Airflow** DAG extracts changed rows to Parquet in **S3**, loads them into **Redshift Serverless** and runs **dbt** models, tests and source freshness. Airflow metrics feed Prometheus and **Grafana**, whose alert rules link to **runbooks**. A weekly operations report and a postmortem template turn job history into client-ready documents. Everything is built so an on-call engineer can find, fix and backfill a failure quickly.

**Demo story:**
1. Seed 10,000 orders in SQL Server; the DAG runs green; dbt marts and tests pass.
2. Show the Grafana dashboard: run duration, rows loaded, freshness.
3. Rename a source column; the next run fails at extract; the alert fires with a runbook link.
4. Apply the runbook fix, backfill the interval, tests and freshness are green again.
5. Generate the postmortem and the weekly operations report.
6. Repeat 1 to 4 on AWS.

## 2. Requirement coverage matrix

Each row is a requirement found in the mapped jobs, in generic words (no company names). `Covered by` points to code or config. `Proof` points to a file in `proof/`.

| Requirement | Covered by | Proof |
|---|---|---|
| SQL: write, debug, optimise | dbt models, `sql/diagnostics/*.sql` | `logs/query-plans.txt` |
| Cloud data warehouse operations (Redshift or Snowflake) | Redshift Serverless | `logs/redshift-sys-query.txt` |
| Relational sources such as SQL Server or Oracle | SQL Server 2022, RDS for SQL Server | `logs/extract.txt` |
| Monitoring and supporting scheduled ETL/ELT jobs | Airflow DAG, StatsD, Grafana | `screenshots/02-grafana-elt.png` |
| Incident and problem management | alert, runbook, drill, postmortem | `logs/incident-drill.txt`, `docs/postmortems/` |
| Root-cause analysis and preventative measures | postmortem actions, schema-drift check task | `docs/postmortems/schema-drift.md` |
| Runbooks, knowledge articles, standards | `runbooks/`, `docs/standards.md` | `runbooks/` |
| Automation scripts and monitoring standards | `scripts/`, alert rules as code | `observability/alerts.yaml` |
| Client-facing reporting | weekly operations report | `logs/weekly-report.md` |
| AI judgement and verification | `docs/AI_USAGE.md` | `docs/AI_USAGE.md` |

Mapped jobs (internal, kept out of the repo): 44. Headline items: SQL, Redshift, SQL Server, ELT job support, incident management, runbooks.

## 3. Architecture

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

## 4. Repository layout

```
airflow/dags/  plugins/  docker-compose.yml
dbt/models/staging  intermediate  marts   tests/  macros/  profiles.yml.example
source/        SQL Server schema and seed scripts
sql/diagnostics/   observability/ (Prometheus, Grafana, alerts)
runbooks/  docs/postmortems/  tools/ (report.py)
infra/  scripts/  proof/
```

## 5. Features (end-to-end)

### F1: Extract and load
- Airflow tasks read rows changed since the watermark from SQL Server, write Parquet to S3 (MinIO locally) and `COPY` into the warehouse raw schema.
- **Accept:** row counts match between source and raw tables.

### F2: dbt transform and tests
- Staging, an incremental `fct_orders` and a `dim_customers` mart; tests and source freshness run as DAG tasks; dbt docs generated.
- **Accept:** `dbt build` is green on both targets.

### F3: Monitoring and alerts
- StatsD metrics for task duration and failures, custom metrics for rows loaded and freshness lag; Grafana dashboard and alert rules `elt_task_failed`, `elt_freshness_lag`.
- **Accept:** a forced failure fires the alert with the runbook URL.

### F4: Incident drill and backfill
- `scripts/incident-drill.sh` renames a source column, waits for the alert, applies the runbook fix (mapping update), runs `airflow dags backfill` for the interval.
- **Accept:** the timeline log shows detect, fix and recover times.

### F5: Operations reporting
- `tools/report.py` builds a weekly report from the Airflow metadata database (runs, failures, MTTR, freshness); postmortem template filled for the drill.
- **Accept:** both documents are saved in `proof/`.

## 6. Data model

- Source: `dbo.customers(id, name, country, updated_at)`, `dbo.orders(id, customer_id, amount, status, updated_at)`
- Warehouse: `raw.orders`, `raw.customers`, `stg_*`, `fct_orders`, `dim_customers`
- `ops.watermarks(table_name, last_value)`

## 7. Interfaces

- **Airflow:** DAG `orders_elt` (hourly), UI and REST API for backfill
- **Grafana:** dashboard `ELT operations`; alert rules as code
- **CLI:** `scripts/incident-drill.sh`, `tools/report.py`

## 8. Test plan

| Layer | Test |
|---|---|
| Python | pytest: DAG import and structure, extract watermark logic |
| dbt | schema tests, freshness, one singular test on totals |
| SQL | diagnostics queries run without error |
| End-to-end | full DAG run on the local stack |
| Headline | incident drill with timings |

## 9. Phase 1: Local

Docker Compose runs SQL Server, MinIO, PostgreSQL (warehouse stand-in), Airflow, the statsd exporter, Prometheus and Grafana.

- [ ] `tests/`: pytest, dbt test output
- [ ] `logs/`: extract, dbt-build, incident-drill, query-plans, weekly-report.md
- [ ] `screenshots/01-airflow-dag.png`, `02-grafana-elt.png`, `03-alert-firing.png`, `04-dbt-docs.png`, `05-ci.png`

## 10. Phase 2: Cloud (AWS)

| Local | AWS |
|---|---|
| SQL Server container | RDS for SQL Server Express |
| MinIO | S3 |
| PostgreSQL warehouse | Redshift Serverless |
| Airflow Compose | Airflow Compose on one EC2 instance (SSM, no SSH) |
| `.env` | Secrets Manager |

`scripts/deploy.sh`:
1. `terraform apply` creates VPC (public subnets), RDS for SQL Server, Redshift Serverless namespace and workgroup, S3, EC2 with an IAM role, secrets.
2. Seed SQL Server; start Airflow on EC2 with the dbt project and the `redshift` target.
3. Trigger the DAG and capture the green run.
4. Run the incident drill against the cloud stack.

- [ ] `screenshots/01-cloud-grafana-elt.png`, `02-cloud-airflow-dag.png`
- [ ] `logs/cloud-incident-drill.txt`, `logs/redshift-sys-query.txt`, `resources.txt`

## 11. Phase 3: Destroy

`destroy.sh` pauses the DAG, empties S3, then `terraform destroy`. `verify-destroyed.sh` checks for no Redshift workgroup or namespace, RDS instance, EC2 instance, EBS volume or S3 bucket tagged for the project.

## 12. Out of scope

No Snowflake account, no CDC streaming, no PagerDuty, no multi-client tenancy.
