#!/usr/bin/env bash
# Headline drill: rename a source column, watch the alert fire, apply the runbook fix, backfill, recover.
# Writes a timestamped timeline and an MTTR figure. Works against the local stack and the cloud stack.
source "$(dirname "$0")/_lib.sh"
load_env
PHASE_DIR=${PHASE_DIR:-proof/phase1-local}
LOG=${DRILL_LOG:-$PHASE_DIR/logs/incident-drill.txt}
JSON=${DRILL_JSON:-.local/drill-timeline.json}
SINK=${ALERT_SINK_URL:-http://127.0.0.1:${PORT_ALERT_SINK}}
mkdir -p "$(dirname "$LOG")" "$(dirname "$JSON")"
: > "$LOG"
now() { date -u +%Y-%m-%dT%H:%M:%SZ; }
epoch() { date -u -d "$1" +%s; }
say() { echo "$(now) $*" | tee -a "$LOG"; }
src() { af python /opt/airflow/source/sql.py "$1"; }

run_dag() { # run_dag -> prints "<run_id> <state>" after the run finishes
  local run_id state
  run_id=$(af airflow dags trigger -o json orders_elt | python scripts/ajson.py | python -c "import sys,json; print(json.load(sys.stdin)[0]['dag_run_id'])")
  wait_run "$run_id"
}
wait_run() { # wait_run <run_id>
  local state
  for _ in $(seq 1 120); do
    state=$(af airflow dags list-runs -d orders_elt -o json | python scripts/ajson.py | python -c "import sys,json; r=[x for x in json.load(sys.stdin) if x['run_id']=='$1']; print(r[0]['state'] if r else 'none')")
    case "$state" in success|failed) echo "$state"; return;; esac
    sleep 5
  done
  echo timeout
}
alert_status() { # alert_status <firing|resolved> -> prints the matching alert JSON line or nothing
  curl -fs "$SINK/alerts" | python -c "
import sys,json
a=[x for x in json.load(sys.stdin) if x['alertname']=='elt_task_failed' and x['status']=='$1']
print(json.dumps(a[-1]) if a else '')"
}
wait_alert() { # wait_alert <status> <seconds>
  local out
  for _ in $(seq 1 "$(( $2 / 3 ))"); do out=$(alert_status "$1"); [ -n "$out" ] && { echo "$out"; return 0; }; sleep 3; done
  return 1
}

say "DRILL START (stack: ${DRILL_STACK:-local})"
curl -fs -X DELETE "$SINK/alerts" >/dev/null
# Re-runnable: put the source and the column map back to the baseline schema first.
src "IF COL_LENGTH('dbo.orders', 'total_amount') IS NOT NULL EXEC sp_rename 'dbo.orders.total_amount', 'amount', 'COLUMN'"
"$ROOT/scripts/apply-column-map.sh" orders amount amount >/dev/null
say "step 1: baseline run"
[ "$(run_dag)" = "success" ] || { say "baseline run failed"; exit 1; }
say "baseline run green"

say "step 2: client application changes 50 orders (new watermark rows)"
src "UPDATE TOP (50) dbo.orders SET status = 'shipped', updated_at = SYSUTCDATETIME() WHERE status = 'paid'"
T_BREAK=$(now)
say "step 3: INCIDENT: source team renames dbo.orders.amount to total_amount"
src "EXEC sp_rename 'dbo.orders.amount', 'total_amount', 'COLUMN'"
src "UPDATE TOP (20) dbo.orders SET status = 'cancelled', updated_at = SYSUTCDATETIME() WHERE status = 'placed'"

say "step 4: next DAG run (hourly schedule)"
FAILED_RUN=$(af airflow dags trigger -o json orders_elt | python scripts/ajson.py | python -c "import sys,json; print(json.load(sys.stdin)[0]['dag_run_id'])")
STATE=$(wait_run "$FAILED_RUN")
say "run $FAILED_RUN finished: $STATE (expected failed at check_schema)"
[ "$STATE" = "failed" ] || { say "expected a failed run"; exit 1; }
af airflow tasks states-for-dag-run orders_elt "$FAILED_RUN" 2>/dev/null | grep -E "check_schema|extract_orders" | tee -a "$LOG" || true

say "step 5: waiting for the Grafana alert elt_task_failed"
ALERT=$(wait_alert firing 120) || { say "alert did not fire"; exit 1; }
T_DETECT=$(now)
RUNBOOK=$(echo "$ALERT" | python -c "import sys,json; print(json.load(sys.stdin)['runbook_url'])")
say "ALERT FIRING: $ALERT"
case "$RUNBOOK" in *runbooks/schema-drift.md) say "alert links the runbook: $RUNBOOK";; *) say "alert has no schema-drift runbook link"; exit 1;; esac
[ -n "${ON_ALERT_CMD:-}" ] && { say "capturing alert evidence"; eval "$ON_ALERT_CMD" >>"$LOG" 2>&1 || true; }

say "step 6: apply the runbook fix (update the column map)"
"$ROOT/scripts/apply-column-map.sh" orders amount total_amount | tee -a "$LOG"
T_FIX=$(now)
say "fix applied"

say "step 7: backfill the interval of the failure"
HOUR=$(date -u -d "$T_BREAK" +%Y-%m-%dT%H:00:00)
af airflow dags backfill --reset-dagruns -y -s "$HOUR" -e "$HOUR" orders_elt 2>&1 | tail -5 | tee -a "$LOG"
BF=$(af airflow dags list-runs -d orders_elt -o json | python scripts/ajson.py | python -c "import sys,json; r=[x for x in json.load(sys.stdin) if x['run_id'].startswith('backfill')]; print(r[0]['run_id']+' '+r[0]['state'] if r else 'none')")
say "backfill run: $BF"
case "$BF" in *success) ;; *) say "backfill did not succeed"; exit 1;; esac
af airflow tasks states-for-dag-run orders_elt "${BF%% *}" 2>/dev/null | grep -E "dbt_test|dbt_freshness|reconcile" | tee -a "$LOG" || true

say "step 8: waiting for the alert to resolve"
wait_alert resolved 150 >/dev/null || { say "alert did not resolve"; exit 1; }
T_RECOVER=$(now)
say "ALERT RESOLVED. dbt tests and source freshness green in the backfill run"

D_DETECT=$(( $(epoch "$T_DETECT") - $(epoch "$T_BREAK") ))
D_FIX=$(( $(epoch "$T_FIX") - $(epoch "$T_DETECT") ))
D_RECOVER=$(( $(epoch "$T_RECOVER") - $(epoch "$T_BREAK") ))
cat > "$JSON" <<J
{"break":"$T_BREAK","detect":"$T_DETECT","fix":"$T_FIX","recover":"$T_RECOVER","detect_seconds":$D_DETECT,"fix_seconds":$D_FIX,"mttr_seconds":$D_RECOVER,"runbook_url":"$RUNBOOK","failed_run":"$FAILED_RUN","backfill_run":"${BF%% *}"}
J
say "TIMELINE: break=$T_BREAK detect=$T_DETECT (+${D_DETECT}s) fix=$T_FIX recover=$T_RECOVER"
say "MTTR (break to recover): ${D_RECOVER}s; time to detect ${D_DETECT}s; detect to fix ${D_FIX}s"
say "cleanup: restore the baseline schema and column map (the drill is re-runnable)"
src "EXEC sp_rename 'dbo.orders.total_amount', 'amount', 'COLUMN'"
"$ROOT/scripts/apply-column-map.sh" orders amount amount >/dev/null
if [ -z "${DRILL_STACK:-}" ]; then
  python tools/report.py postmortem --timeline "$JSON" --template docs/postmortems/TEMPLATE.md --out docs/postmortems/schema-drift.md >/dev/null
  say "postmortem written: docs/postmortems/schema-drift.md"
fi
say "DRILL PASS"
