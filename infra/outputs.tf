output "bucket" { value = aws_s3_bucket.lake.bucket }
output "secret_id" { value = aws_secretsmanager_secret.app.id }
output "instance_id" { value = aws_instance.host.id }
output "host_public_ip" { value = aws_instance.host.public_ip }
output "rds_endpoint" { value = aws_db_instance.source.address }
output "redshift_endpoint" { value = aws_redshiftserverless_workgroup.this.endpoint[0].address }
output "redshift_workgroup" { value = aws_redshiftserverless_workgroup.this.workgroup_name }
output "redshift_copy_role_arn" { value = aws_iam_role.redshift_copy.arn }
