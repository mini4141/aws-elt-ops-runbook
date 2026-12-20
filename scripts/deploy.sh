#!/usr/bin/env bash
# Deploy the cloud stack from this PC: Terraform, code bundle, Airflow on EC2 (SSM, no SSH), seed, DAG run.
source "$(dirname "$0")/_lib.sh"
export AWS_PROFILE=deployer AWS_DEFAULT_REGION=ap-southeast-2 AWS_PAGER=""
mkdir -p .local
aws sts get-caller-identity --query Arn --output text >/dev/null || { echo "AWS profile deployer does not work" >&2; exit 1; }
[ -f .local/cloud-start ] || date -u +%Y-%m-%dT%H:%M:%SZ > .local/cloud-start
echo "cloud window start: $(cat .local/cloud-start)"

MYIP=$(curl -fs https://checkip.amazonaws.com | tr -d '[:space:]')
terraform -chdir=infra init -input=false >/dev/null
terraform -chdir=infra apply -input=false -auto-approve -var "allowed_cidr=${MYIP}/32"
tf() { terraform -chdir=infra output -raw "$1"; }
BUCKET=$(tf bucket); SECRET=$(tf secret_id); IID=$(tf instance_id)

echo "bundle -> s3://$BUCKET/deploy/bundle.tgz"
git ls-files -co --exclude-standard | grep -v '^proof/' | tr '\n' '\0' | xargs -0 tar czf .local/bundle.tgz
aws s3 cp .local/bundle.tgz "s3://$BUCKET/deploy/bundle.tgz" --only-show-errors

echo "waiting for the SSM agent and the host bootstrap"
for _ in $(seq 1 60); do
  [ "$(aws ssm describe-instance-information --filters Key=InstanceIds,Values=$IID --query 'InstanceInformationList[0].PingStatus' --output text 2>/dev/null)" = Online ] && break; sleep 10
done
run() { "$ROOT/scripts/cloud-run.sh" "$@"; }
run "until [ -f /opt/elt/ready ]; do sleep 5; done; echo host ready" 600

run "set -e; aws s3 cp s3://$BUCKET/deploy/bundle.tgz /tmp/bundle.tgz --only-show-errors; tar xzf /tmp/bundle.tgz; scripts/cloud-env.sh $SECRET; docker compose up -d --build > /var/log/elt-up.log 2>&1; tail -3 /var/log/elt-up.log" 1500
run "set -e; for i in \$(seq 1 60); do curl -fs localhost:8080/health >/dev/null && break; sleep 5; done; docker compose exec -T airflow-scheduler python /opt/airflow/source/seed.py; docker compose exec -T airflow-scheduler airflow dags unpause orders_elt" 600
echo "deployed. Airflow http://$(tf host_public_ip):8080  Grafana http://$(tf host_public_ip):3000 (restricted to your IP)"
