#!/usr/bin/env bash
# Usage: capture-proof.sh <phase1-local|phase2-cloud> <file.png:shot>...   (shots: airflow-dag grafana-elt alert-firing dbt-docs ci)
# Captures screenshots with headless Chrome through Playwright (no browser download).
source "$(dirname "$0")/_lib.sh"
load_env
PHASE=${1:?phase}; shift || true
OUT="proof/$PHASE/screenshots"
if [ -z "${CHROME_PATH:-}" ]; then
  for c in "C:/Program Files/Google/Chrome/Application/chrome.exe" /usr/bin/google-chrome; do [ -e "$c" ] && CHROME_PATH=$c && break; done
fi
export CHROME_PATH
export ADMIN_USER=$AIRFLOW_ADMIN_USER AIRFLOW_PASSWORD=${UI_PASSWORD:-$AIRFLOW_ADMIN_PASSWORD} GRAFANA_PASSWORD=${UI_PASSWORD:-$GRAFANA_ADMIN_PASSWORD}
export AIRFLOW_URL=${AIRFLOW_URL:-http://127.0.0.1:$PORT_AIRFLOW} GRAFANA_URL=${GRAFANA_URL:-http://127.0.0.1:$PORT_GRAFANA}
export CI_URL=${CI_URL:-https://github.com/mini4141/aws-elt-ops-runbook/actions}
[ -d tools/screenshots/node_modules ] || (cd tools/screenshots && npm install --no-audit --no-fund --silent)
if [[ "$*" == *":dbt-docs"* ]]; then
  (cd "proof/$PHASE/dbt-docs" && python -m http.server 8765 >/dev/null 2>&1 & echo $! > "$ROOT/.local/docs-server.pid"); sleep 2
  export DOCS_URL=http://127.0.0.1:8765
fi
node tools/screenshots/capture.mjs "$OUT" "$@"
[ -f .local/docs-server.pid ] && { kill "$(cat .local/docs-server.pid)" 2>/dev/null || true; rm -f .local/docs-server.pid; }
ls -1 "$OUT"
