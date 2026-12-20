#!/usr/bin/env bash
# Every local test layer. Exits non-zero when one fails. Output goes to $PHASE_DIR/tests and logs.
source "$(dirname "$0")/_lib.sh"
load_env
export PHASE_DIR=${PHASE_DIR:-proof/phase1-local}
T="$PHASE_DIR/tests"; L="$PHASE_DIR/logs"
mkdir -p "$T" "$L" .local
FAILED=()
layer() { # layer <name> <command...>
  local name=$1; shift
  echo "=== LAYER $name"
  if "$@" > ".local/layer-$name.log" 2>&1; then echo "PASS $name"; else echo "FAIL $name"; tail -30 ".local/layer-$name.log"; FAILED+=("$name"); fi
  cp ".local/layer-$name.log" "$T/layer-$name.log"
}

l_pytest() { af python -m pytest /opt/airflow/tests -q --junitxml=/tmp/pytest.xml -p no:cacheprovider; local rc=$?; dc cp airflow-scheduler:/tmp/pytest.xml "$T/pytest-junit.xml"; return $rc; }
l_e2e() {
  local run state
  run=$(af airflow dags trigger -o json orders_elt | python scripts/ajson.py | python -c "import sys,json; print(json.load(sys.stdin)[0]['dag_run_id'])")
  for _ in $(seq 1 120); do
    state=$(af airflow dags list-runs -d orders_elt -o json | python scripts/ajson.py | python -c "import sys,json; r=[x for x in json.load(sys.stdin) if x['run_id']=='$run']; print(r[0]['state'] if r else 'none')")
    [ "$state" = success ] && break; [ "$state" = failed ] && break; sleep 5
  done
  af airflow tasks states-for-dag-run orders_elt "$run"
  for t in extract_orders load_orders extract_customers load_customers reconcile; do
    echo "----- task $t"; af bash -c "grep -hE 'extract |load |reconcile ' '/opt/airflow/logs/dag_id=orders_elt/run_id=$run/task_id=$t/attempt=1.log'" || true
  done > "$L/extract.txt"
  [ "$state" = success ]
}
l_dbt() {
  local d="/home/airflow/dbt-venv/bin/dbt"
  af bash -c "cd /opt/airflow/dbt && $d build --target ${DBT_TARGET:-local} && $d source freshness --target ${DBT_TARGET:-local} && $d docs generate --target ${DBT_TARGET:-local}"
  dc cp airflow-scheduler:/tmp/dbt-target/run_results.json "$T/dbt-run_results.json" 
  mkdir -p "$PHASE_DIR/dbt-docs"
  for f in index.html manifest.json catalog.json; do dc cp "airflow-scheduler:/tmp/dbt-target/$f" "$PHASE_DIR/dbt-docs/$f"; done
}
l_sql() { "$ROOT/scripts/run-diagnostics.sh"; }
l_drill() {
  [ "${CAPTURE:-0}" = 1 ] && export ON_ALERT_CMD="scripts/capture-proof.sh ${PHASE_DIR#proof/} 03-alert-firing.png:alert-firing"
  "$ROOT/scripts/incident-drill.sh"
}
l_report() { af python /opt/airflow/tools/report.py weekly > "$L/weekly-report.md" && cat "$L/weekly-report.md"; }

LAYERS=${LAYERS:-pytest e2e-dag dbt-build sql-diagnostics incident-drill ops-report}
want() { [[ " $LAYERS " == *" $1 "* ]]; }
want pytest && layer pytest l_pytest
want e2e-dag && layer e2e-dag l_e2e
want dbt-build && layer dbt-build l_dbt
want sql-diagnostics && layer sql-diagnostics l_sql
want incident-drill && layer incident-drill l_drill
want ops-report && layer ops-report l_report
[ -f .local/layer-dbt-build.log ] && cp .local/layer-dbt-build.log "$L/dbt-build.txt"
echo "=== SUMMARY"
if [ ${#FAILED[@]} -gt 0 ]; then echo "FAILED layers: ${FAILED[*]}"; exit 1; fi
echo "ALL LAYERS PASS"
