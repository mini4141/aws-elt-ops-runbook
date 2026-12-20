#!/usr/bin/env bash
# Usage: apply-column-map.sh <table> <logical_column> <source_column>
# The schema-drift runbook fix: point a logical column at its new name in the source.
set -euo pipefail
cd "$(dirname "$0")/.."
table=$1; logical=$2; source_col=$3
f=airflow/config/column_map.yaml
awk -v t="$table" -v k="$logical" -v v="$source_col" '
  /^[a-z]/ { cur = ($1 == t ":") }
  cur && $1 == k ":" { print "  " k ": " v; next }
  { print }' "$f" > "$f.tmp" && mv "$f.tmp" "$f"
grep -A6 "^$table:" "$f"
