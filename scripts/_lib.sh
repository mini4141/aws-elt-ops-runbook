#!/usr/bin/env bash
# Shared helpers. Source this file; do not run it.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
export MSYS_NO_PATHCONV=1
command -v python >/dev/null 2>&1 || python() { python3 "$@"; }

load_env() {
  [ -f .env ] || cp .env.example .env
  set -a; . ./.env; set +a
}

dc() { docker compose "$@"; }

# Run a command in the scheduler container.
af() { dc exec -T airflow-scheduler "$@"; }

wait_for() { # wait_for <seconds> <description> <command...>
  local limit=$1 desc=$2; shift 2
  local start=$SECONDS
  until "$@" >/dev/null 2>&1; do
    if (( SECONDS - start > limit )); then echo "timeout waiting for: $desc" >&2; return 1; fi
    sleep 3
  done
}

# Wait for the latest run of a DAG to reach a final state; print it.
dag_state() { # dag_state <dag_id> [run_id]
  af airflow dags list-runs -d "$1" -o json 2>/dev/null | python -c "import sys,json; r=json.load(sys.stdin); print(r[0]['state'] if r else 'none')"
}
