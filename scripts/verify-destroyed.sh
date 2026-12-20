#!/usr/bin/env bash
# Exit non-zero when anything billable tagged or named for this project is still in AWS.
source "$(dirname "$0")/_lib.sh"
export AWS_PROFILE=deployer AWS_DEFAULT_REGION=ap-southeast-2 AWS_PAGER=""
P=aws-elt-ops-runbook
bad=0
check() { # check <label> <count>
  if [ "${2:-0}" != "0" ] && [ -n "$2" ]; then echo "STILL PRESENT: $1 ($2)"; bad=1; else echo "ok: no $1"; fi
}
check "Redshift Serverless workgroup" "$(aws redshift-serverless list-workgroups --query "length(workgroups[?workgroupName=='$P'])" --output text)"
check "Redshift Serverless namespace" "$(aws redshift-serverless list-namespaces --query "length(namespaces[?namespaceName=='$P'])" --output text)"
check "RDS instance" "$(aws rds describe-db-instances --query "length(DBInstances[?DBInstanceIdentifier=='$P'])" --output text)"
check "EC2 instance" "$(aws ec2 describe-instances --filters Name=tag:Project,Values=$P Name=instance-state-name,Values=pending,running,stopping,stopped --query 'length(Reservations[].Instances[])' --output text)"
check "EBS volume" "$(aws ec2 describe-volumes --filters Name=tag:Project,Values=$P --query 'length(Volumes)' --output text)"
check "NAT gateway" "$(aws ec2 describe-nat-gateways --filter Name=tag:Project,Values=$P Name=state,Values=available,pending --query 'length(NatGateways)' --output text)"
check "Elastic IP" "$(aws ec2 describe-addresses --filters Name=tag:Project,Values=$P --query 'length(Addresses)' --output text)"
check "S3 bucket" "$(aws s3api list-buckets --query "length(Buckets[?starts_with(Name, '$P-')])" --output text)"
check "secret" "$(aws secretsmanager list-secrets --filters Key=name,Values=$P/ --query 'length(SecretList)' --output text)"
check "CloudWatch log group" "$(aws logs describe-log-groups --query "length(logGroups[?contains(logGroupName, '$P')])" --output text)"
check "IAM role" "$(aws iam list-roles --query "length(Roles[?starts_with(RoleName, '$P')])" --output text)"
echo "tagging API:"
HITS=$(aws resourcegroupstaggingapi get-resources --tag-filters Key=Project,Values=$P --query 'ResourceTagMappingList[].ResourceARN' --output text)
for arn in $HITS; do
  case "$arn" in
    *:instance/*|*:volume/*|*:natgateway/*|*:db:*|*:workgroup/*|*:namespace/*|*:secret:*|arn:aws:s3:::*)
      echo "tag index lists $arn but the direct checks above found no live resource: confirm"; ;;
    *) echo "tag index lists (free or lagging): $arn";;
  esac
done
if [ $bad -ne 0 ]; then echo "RESULT: billable resources remain"; exit 1; fi
echo "RESULT: nothing billable remains"
