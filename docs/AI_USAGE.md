# AI usage

An AI coding assistant (Claude Code) wrote the first version of the code, configuration, runbooks and documents in this repository from `SPECS.md` and `CLAUDE.md`.

How the output was reviewed and tested:

- Everything runs end to end, not just compiles: `scripts/test-all.sh` runs pytest, a full DAG run, `dbt build` with source freshness, the SQL diagnostics and the incident drill, and saves the output under `proof/`.
- Behaviour was checked against the real services: the alert only counts as working when Grafana delivered a webhook with the runbook link, and the recovery only counts when the alert resolved after a backfill.
- Failures found along the way were fixed from evidence, for example the MinIO image that no longer pulls, Grafana alert templates that do not accept environment variables, and a path conversion that broke a helper script. Each is in `docs/DECISIONS.md` or `PROGRESS.md`.
- Cloud resources came only from Terraform, were destroyed after the proof was captured, and `scripts/verify-destroyed.sh` confirmed nothing billable remained.
- Judgement calls (what to alert on, how to fix the drift, which data to keep) are written down as decisions so a person can disagree with them.
