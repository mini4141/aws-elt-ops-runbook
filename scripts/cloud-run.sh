#!/usr/bin/env bash
# Usage: cloud-run.sh '<command to run in /opt/elt on the host>' [timeout-seconds]
# Runs a command on the EC2 host through SSM Run Command (no SSH) and prints the output.
source "$(dirname "$0")/_lib.sh"
export AWS_PROFILE=deployer AWS_DEFAULT_REGION=ap-southeast-2 AWS_PAGER=""
IID=$(terraform -chdir=infra output -raw instance_id)
T=${2:-900}
id=$(aws ssm send-command --instance-ids "$IID" --document-name AWS-RunShellScript --timeout-seconds "$T" \
  --parameters "commands=[\"export HOME=/root COMPOSE_FILE=docker-compose.yml:docker-compose.cloud.yml; cd /opt/elt; $1\"]" \
  --query Command.CommandId --output text)
for _ in $(seq 1 $(( T / 5 ))); do
  status=$(aws ssm get-command-invocation --command-id "$id" --instance-id "$IID" --query Status --output text 2>/dev/null || echo Pending)
  case "$status" in Success|Failed|Cancelled|TimedOut) break;; esac; sleep 5
done
aws ssm get-command-invocation --command-id "$id" --instance-id "$IID" --query StandardOutputContent --output text
aws ssm get-command-invocation --command-id "$id" --instance-id "$IID" --query StandardErrorContent --output text >&2
[ "$status" = Success ]
