#!/usr/bin/env bash
# Push the current working tree to the EC2 host (code only; .env and state stay untouched).
source "$(dirname "$0")/_lib.sh"
export AWS_PROFILE=deployer AWS_DEFAULT_REGION=ap-southeast-2 AWS_PAGER=""
BUCKET=$(terraform -chdir=infra output -raw bucket)
git ls-files -co --exclude-standard | grep -v '^proof/' | tr '\n' '\0' | xargs -0 tar czf .local/bundle.tgz
aws s3 cp .local/bundle.tgz "s3://$BUCKET/deploy/bundle.tgz" --only-show-errors
"$ROOT/scripts/cloud-run.sh" "aws s3 cp s3://$BUCKET/deploy/bundle.tgz /tmp/bundle.tgz --only-show-errors && tar xzf /tmp/bundle.tgz && echo synced" 300
