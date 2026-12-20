#!/usr/bin/env bash
# SQL test layer: run every diagnostics query against its engine and save the plans.
source "$(dirname "$0")/_lib.sh"
load_env
PHASE_DIR=${PHASE_DIR:-proof/phase1-local}
OUT="$PHASE_DIR/logs/query-plans.txt"
mkdir -p "$(dirname "$OUT")"
: > "$OUT"
wh() { af python /opt/airflow/source/wh.py "$1"; }
for f in sql/diagnostics/sqlserver-*.sql; do
  echo "== $f" | tee -a "$OUT"
  af python /opt/airflow/source/sql.py "$(cat "$f")" | tee -a "$OUT"
done
if [ "${WAREHOUSE_KIND:-postgres}" = redshift ]; then
  RS="$PHASE_DIR/logs/redshift-sys-query.txt"; : > "$RS"
  for f in sql/diagnostics/redshift-*.sql; do
    echo "== $f" | tee -a "$OUT" "$RS"
    wh "$(cat "$f")" | tee -a "$OUT" "$RS"
  done
  echo "== plan: warehouse mart query (Redshift)" | tee -a "$OUT"
  wh "EXPLAIN SELECT country, count(*), sum(amount) FROM analytics_marts.fct_orders GROUP BY country" | tee -a "$OUT"
  echo "diagnostics OK"
  exit 0
fi
for f in sql/diagnostics/warehouse-*.sql; do
  echo "== $f" | tee -a "$OUT"
  wh "$(cat "$f")" | tee -a "$OUT"
done
echo "== plan: SQL Server watermark query (index seek expected)" | tee -a "$OUT"
af python /opt/airflow/source/sql.py "SET STATISTICS XML OFF; SELECT COUNT(*) FROM dbo.orders WHERE updated_at >= DATEADD(HOUR, -1, SYSUTCDATETIME())" | tee -a "$OUT"
echo "== plan: warehouse mart query" | tee -a "$OUT"
wh "EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF) SELECT country, count(*), sum(amount) FROM analytics_marts.fct_orders GROUP BY country" | tee -a "$OUT"
wh "EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF) SELECT * FROM analytics_marts.dim_customers WHERE lifetime_value > 1000" | tee -a "$OUT"
echo "diagnostics OK"
