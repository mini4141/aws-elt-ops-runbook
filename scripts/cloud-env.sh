#!/usr/bin/env bash
# Runs on the EC2 host: build .env from the defaults plus the Secrets Manager secret (no secret is ever committed).
set -euo pipefail
cd "$(dirname "$0")/.."
SECRET_ID=${1:?secret id}
export AWS_DEFAULT_REGION=${AWS_REGION:-ap-southeast-2}
cp .env.example .env
aws secretsmanager get-secret-value --secret-id "$SECRET_ID" --query SecretString --output text \
  | python3 -c "
import json,sys,re
secret=json.load(sys.stdin)
lines=open('.env').read().splitlines()
out=[l for l in lines if l.split('=')[0] not in secret]
out+= [f'{k}={v}' for k,v in secret.items()]
out+= ['DBT_TARGET=redshift','LAKE_ENDPOINT=','LAKE_ACCESS_KEY=','LAKE_SECRET_KEY=','PORT_AIRFLOW=8080','BIND_ADDR=0.0.0.0','PORT_GRAFANA=3000']
open('.env','w').write('\n'.join(o for o in out)+'\n')
" 
FERNET=$(python3 -c "import base64,os;print(base64.urlsafe_b64encode(os.urandom(32)).decode())")
sed -i '/^AIRFLOW_FERNET_KEY=/d;/^AIRFLOW_SECRET_KEY=/d' .env
{ echo "AIRFLOW_FERNET_KEY=$FERNET"; echo "AIRFLOW_SECRET_KEY=$(openssl rand -hex 16)"; echo "POSTGRES_PASSWORD=$(openssl rand -hex 12)"; } >> .env
sed -i 's/^COMPOSE_PROJECT_NAME=.*/COMPOSE_PROJECT_NAME=aws-elt-ops-runbook/' .env
chmod 600 .env
cp dbt/profiles.yml.example dbt/profiles.yml
echo ".env written ($(wc -l < .env) lines)"
