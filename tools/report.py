"""Operations reporting.

  report.py weekly   -> client-facing weekly report (Markdown) from the Airflow metadata database
  report.py postmortem --timeline drill.json --template TEMPLATE.md -> filled postmortem
"""
from __future__ import annotations

import argparse
import json
import os
from datetime import datetime, timedelta, timezone
from pathlib import Path

DAG_ID = "orders_elt"


def fmt_seconds(s: float) -> str:
    s = int(s)
    return f"{s // 60} min {s % 60} s" if s >= 60 else f"{s} s"


def weekly(days: int) -> str:
    import sqlalchemy as sa

    engine = sa.create_engine(os.environ["AIRFLOW__DATABASE__SQL_ALCHEMY_CONN"])
    since = datetime.now(timezone.utc) - timedelta(days=days)
    with engine.connect() as c:
        runs = c.execute(sa.text(
            "SELECT run_id, state, start_date, end_date FROM dag_run WHERE dag_id = :d AND start_date >= :s ORDER BY start_date"),
            {"d": DAG_ID, "s": since}).fetchall()
        failures = c.execute(sa.text(
            "SELECT task_id, COUNT(*) FROM task_instance WHERE dag_id = :d AND state = 'failed' AND start_date >= :s GROUP BY task_id ORDER BY 2 DESC"),
            {"d": DAG_ID, "s": since}).fetchall()
    ok = [r for r in runs if r.state == "success"]
    bad = [r for r in runs if r.state == "failed"]
    durations = [(r.end_date - r.start_date).total_seconds() for r in ok if r.end_date]
    mttrs = []
    for f in bad:
        nxt = next((r for r in ok if r.start_date > f.start_date and r.end_date), None)
        if nxt and f.end_date:
            mttrs.append((nxt.end_date - f.start_date).total_seconds())
    lag = freshness_lag()
    lines = [
        f"# Weekly operations report: DAG `{DAG_ID}`",
        f"Period: last {days} days, generated {datetime.now(timezone.utc):%Y-%m-%d %H:%M} UTC from the Airflow metadata database.",
        "",
        "| Metric | Value |", "|---|---|",
        f"| Runs | {len(runs)} |",
        f"| Successful | {len(ok)} |",
        f"| Failed | {len(bad)} |",
        f"| Success rate | {100 * len(ok) / len(runs):.0f}% |" if runs else "| Success rate | n/a |",
        f"| Average successful run | {fmt_seconds(sum(durations) / len(durations))} |" if durations else "| Average successful run | n/a |",
        f"| MTTR (failed run to next green run) | {fmt_seconds(sum(mttrs) / len(mttrs))} |" if mttrs else "| MTTR | no recovered failures |",
        f"| Data freshness now | {fmt_seconds(lag)} since the last load |" if lag is not None else "| Data freshness now | n/a |",
        "", "## Failures by task", "",
    ]
    lines += [f"- `{t}`: {n}" for t, n in failures] or ["- none"]
    lines += ["", "## Notes", "", "- Every failure has a runbook link in its alert (`observability/alerts.yaml`).",
              "- Open actions are tracked in the postmortems under `docs/postmortems/`."]
    return "\n".join(lines) + "\n"


def freshness_lag() -> float | None:
    import psycopg2

    try:
        conn = psycopg2.connect(host=os.environ["WAREHOUSE_HOST"], port=os.environ["WAREHOUSE_PORT"], user=os.environ["WAREHOUSE_USER"],
                                password=os.environ["WAREHOUSE_PASSWORD"], dbname=os.environ["WAREHOUSE_DB"], connect_timeout=15)
        cur = conn.cursor()
        cur.execute("SELECT MAX(_loaded_at) FROM elt_raw.orders")
        last = cur.fetchone()[0]
        return (datetime.now(timezone.utc).replace(tzinfo=None) - last).total_seconds() if last else None
    except Exception:
        return None


def postmortem(timeline: Path, template: Path) -> str:
    t = json.loads(timeline.read_text(encoding="utf-8"))
    values = {
        "title": "Source schema drift stopped the nightly load (incident drill)",
        "date": t["break"][:10],
        "severity": "SEV3 (drill, no client data lost)",
        "status": "Resolved",
        "summary": ("The source team renamed `dbo.orders.amount` to `total_amount`. The schema check failed the `orders_elt` run before any "
                    "data moved, Grafana paged the on-call with a link to the runbook, the column map was updated and the missed interval was backfilled."),
        "impact": "No load ran between the break and the recovery. Warehouse data stayed consistent (no partial load) and became stale for the length of the MTTR.",
        "timeline": "\n".join([
            f"- {t['break']}: source column renamed",
            f"- {t['detect']}: alert `elt_task_failed` fired, runbook {t['runbook_url']}",
            f"- {t['fix']}: column map updated (`orders.amount -> total_amount`)",
            f"- {t['recover']}: backfill `{t['backfill_run']}` green, dbt tests and source freshness pass, alert resolved",
        ]),
        "ttd": fmt_seconds(t["detect_seconds"]),
        "ttf": fmt_seconds(t["fix_seconds"]),
        "mttr": fmt_seconds(t["mttr_seconds"]),
        "root_cause": ("A source change without notice. The pipeline read columns by name, so the rename broke the extract query. "
                       "The schema check turned a late, confusing SQL error into a clear failure with the fix hint."),
        "went_well": "- The schema check failed before any load.\n- The alert carried the runbook link.\n- The backfill was cheap because loads use a watermark and upsert by key.",
        "went_badly": "- Nobody told the data team about the change.\n- The fix was a manual edit of the column map.",
        "actions": "- [ ] Add the client change calendar to `docs/standards.md` (owner: delivery lead)\n- [ ] Run the schema check on a 15-minute schedule, not only with the hourly DAG (owner: data platform)\n- [ ] Review the column map in pull requests (owner: data platform)",
    }
    out = template.read_text(encoding="utf-8")
    for k, v in values.items():
        out = out.replace("{{" + k + "}}", v)
    return out


def main() -> None:
    p = argparse.ArgumentParser()
    sub = p.add_subparsers(dest="cmd", required=True)
    w = sub.add_parser("weekly")
    w.add_argument("--days", type=int, default=7)
    w.add_argument("--out")
    m = sub.add_parser("postmortem")
    m.add_argument("--timeline", required=True)
    m.add_argument("--template", required=True)
    m.add_argument("--out", required=True)
    a = p.parse_args()
    text = weekly(a.days) if a.cmd == "weekly" else postmortem(Path(a.timeline), Path(a.template))
    if a.out:
        Path(a.out).parent.mkdir(parents=True, exist_ok=True)
        Path(a.out).write_text(text, encoding="utf-8")
    print(text)


if __name__ == "__main__":
    main()
