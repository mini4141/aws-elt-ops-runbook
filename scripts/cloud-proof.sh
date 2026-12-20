#!/usr/bin/env bash
# Run the cloud tests on the host and collect the phase 2 proof on this PC (redacted).
source "$(dirname "$0")/_lib.sh"
export AWS_PROFILE=deployer AWS_DEFAULT_REGION=ap-southeast-2 AWS_PAGER=""
P=proof/phase2-cloud
mkdir -p $P/logs $P/tests $P/screenshots
MYIP=$(curl -fs https://checkip.amazonaws.com | tr -d '[:space:]')
redact() { sed -E "s/[0-9]{12}/<account-id>/g; s/${MYIP//./\\.}/<deployer-ip>/g"; }
fetch() { "$ROOT/scripts/cloud-run.sh" "cat $1" 300 | redact > "$2"; }
tf() { terraform -chdir=infra output -raw "$1"; }

if [ "${1:-}" != "collect-only" ]; then
  "$ROOT/scripts/cloud-run.sh" 'PHASE_DIR=proof/phase2-cloud DRILL_STACK=cloud LAYERS="e2e-dag dbt-build sql-diagnostics incident-drill ops-report" scripts/test-all.sh 2>&1 | grep -E "LAYER|PASS|FAIL|SUMMARY|ALL LAYERS"' 2700 | tee $P/tests/cloud-test-summary.txt
fi

fetch proof/phase2-cloud/logs/incident-drill.txt $P/logs/cloud-incident-drill.txt
fetch proof/phase2-cloud/logs/redshift-sys-query.txt $P/logs/redshift-sys-query.txt
fetch proof/phase2-cloud/logs/extract.txt $P/logs/cloud-extract.txt
fetch proof/phase2-cloud/logs/weekly-report.md $P/logs/cloud-weekly-report.md
fetch proof/phase2-cloud/logs/dbt-build.txt $P/logs/cloud-dbt-build.txt
for l in e2e-dag dbt-build sql-diagnostics incident-drill ops-report; do fetch .local/layer-$l.log $P/tests/layer-$l.log; done

{
  echo "# Deployed cloud resources (ap-southeast-2). Account id and deployer IP redacted."
  echo; echo "## Terraform outputs"; terraform -chdir=infra output | sed -E 's/(host_public_ip += ).*/\1<redacted>/'
  echo; echo "## EC2"; aws ec2 describe-instances --filters Name=tag:Project,Values=aws-elt-ops-runbook Name=instance-state-name,Values=running --query 'Reservations[].Instances[].[InstanceId,InstanceType,State.Name,Placement.AvailabilityZone]' --output text
  echo; echo "## RDS for SQL Server"; aws rds describe-db-instances --db-instance-identifier aws-elt-ops-runbook --query 'DBInstances[].[DBInstanceIdentifier,Engine,EngineVersion,DBInstanceClass,DBInstanceStatus,PubliclyAccessible,MultiAZ]' --output text
  echo; echo "## Redshift Serverless"; aws redshift-serverless get-workgroup --workgroup-name aws-elt-ops-runbook --query 'workgroup.[workgroupName,status,baseCapacity,publiclyAccessible,enhancedVpcRouting]' --output text
  aws redshift-serverless get-namespace --namespace-name aws-elt-ops-runbook --query 'namespace.[namespaceName,status,dbName,logExports]' --output text
  echo; echo "## S3 (lake bucket, landing objects)"; aws s3 ls "s3://$(tf bucket)/landing/" --recursive --summarize | tail -4
  echo; echo "## Secrets Manager"; aws secretsmanager list-secrets --filters Key=name,Values=aws-elt-ops-runbook/ --query 'SecretList[].Name' --output text
  echo; echo "## CloudWatch Logs"; aws logs describe-log-groups --query "logGroups[?contains(logGroupName, 'aws-elt-ops-runbook')].[logGroupName,retentionInDays]" --output text
  echo; echo "## IAM roles"; aws iam list-roles --query "Roles[?starts_with(RoleName, 'aws-elt-ops-runbook')].RoleName" --output text
  echo; echo "## Tagging API (Project=aws-elt-ops-runbook)"; aws resourcegroupstaggingapi get-resources --tag-filters Key=Project,Values=aws-elt-ops-runbook --query 'ResourceTagMappingList[].ResourceARN' --output text | tr '\t' '\n'
} 2>&1 | redact > $P/resources.txt

UI_PASSWORD=$(aws secretsmanager get-secret-value --secret-id "$(tf secret_id)" --query SecretString --output text | python -c "import sys,json; print(json.load(sys.stdin)['GRAFANA_ADMIN_PASSWORD'])")
IP=$(tf host_public_ip)
export UI_PASSWORD AIRFLOW_URL=http://$IP:8080 GRAFANA_URL=http://$IP:3000
"$ROOT/scripts/capture-proof.sh" phase2-cloud 01-cloud-grafana-elt.png:grafana-elt 02-cloud-airflow-dag.png:airflow-dag
echo "cloud proof collected in $P"
