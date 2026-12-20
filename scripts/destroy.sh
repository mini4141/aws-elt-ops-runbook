#!/usr/bin/env bash
# Destroy everything this project created in AWS. Idempotent: safe to re-run.
source "$(dirname "$0")/_lib.sh"
export AWS_PROFILE=deployer AWS_DEFAULT_REGION=ap-southeast-2 AWS_PAGER=""
cd infra
if [ ! -d .terraform ]; then terraform init -input=false >/dev/null; fi
if [ -f terraform.tfstate ] && terraform output -raw instance_id >/dev/null 2>&1; then
  echo "pausing the DAG"
  "$ROOT/scripts/cloud-run.sh" "docker compose exec -T airflow-scheduler airflow dags pause orders_elt" 120 || echo "(host not reachable, continuing)"
  BUCKET=$(terraform output -raw bucket 2>/dev/null || true)
  [ -n "$BUCKET" ] && { echo "emptying s3://$BUCKET"; aws s3 rm "s3://$BUCKET" --recursive --only-show-errors || true; }
fi
for snap in $(aws redshift-serverless list-snapshots --namespace-name aws-elt-ops-runbook --query 'snapshots[].snapshotName' --output text 2>/dev/null); do
  echo "deleting snapshot $snap"; aws redshift-serverless delete-snapshot --snapshot-name "$snap" >/dev/null || true
done
terraform destroy -input=false -auto-approve -var "allowed_cidr=0.0.0.0/32"
rm -f "$ROOT/.local/cloud-start.done"; [ -f "$ROOT/.local/cloud-start" ] && date -u +%Y-%m-%dT%H:%M:%SZ > "$ROOT/.local/cloud-end"
# Log groups the Redshift service creates by itself are not in Terraform state: remove them by name.
for lg in $(aws logs describe-log-groups --query "logGroups[?contains(logGroupName, 'aws-elt-ops-runbook')].logGroupName" --output text); do
  echo "deleting log group $lg"; aws logs delete-log-group --log-group-name "$lg" || true
done
echo "destroy finished"
