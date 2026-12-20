#!/usr/bin/env bash
# Usage: cloud-run.sh '<command to run in /opt/elt on the host>' [timeout-seconds]
# Runs a command on the EC2 host through SSM Run Command (no SSH) and prints the output.
source "$(dirname "$0")/_lib.sh"
export AWS_PROFILE=deployer AWS_DEFAULT_REGION=ap-southeast-2 AWS_PAGER=""
IID=$(terraform -chdir=infra output -raw instance_id)
T=${2:-900}
mkdir -p .local
CMD="export HOME=/root; mkdir -p /opt/elt; cd /opt/elt; export COMPOSE_FILE=docker-compose.yml:docker-compose.cloud.yml; $1"
python -c "import json,sys; print(json.dumps({'commands':[sys.argv[1]]}))" "$CMD" > .local/ssm-params.json
id=$(aws ssm send-command --instance-ids "$IID" --document-name AWS-RunShellScript --timeout-seconds "$T" \
  --parameters file://.local/ssm-params.json --query Command.CommandId --output text)
status=Pending
for _ in $(seq 1 $(( T / 5 + 12 ))); do
  status=$(aws ssm get-command-invocation --command-id "$id" --instance-id "$IID" --query Status --output text 2>/dev/null || echo Pending)
  case "$status" in Success|Failed|Cancelled|TimedOut) break;; esac; sleep 5
done
aws ssm get-command-invocation --command-id "$id" --instance-id "$IID" --query StandardOutputContent --output text
aws ssm get-command-invocation --command-id "$id" --instance-id "$IID" --query StandardErrorContent --output text >&2
[ "$status" = Success ]
