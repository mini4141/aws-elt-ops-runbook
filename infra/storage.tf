resource "random_id" "suffix" {
  byte_length = 3
}

resource "aws_s3_bucket" "lake" {
  bucket        = "${var.project}-${random_id.suffix.hex}"
  force_destroy = true
}

resource "aws_s3_bucket_public_access_block" "lake" {
  bucket                  = aws_s3_bucket.lake.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "random_password" "sql" {
  length  = 24
  special = false
}

resource "random_password" "redshift" {
  length      = 24
  special     = false
  min_upper   = 1
  min_lower   = 1
  min_numeric = 1
}

resource "random_password" "ui" {
  length  = 20
  special = false
}

resource "aws_secretsmanager_secret" "app" {
  name                    = "${var.project}/app-${random_id.suffix.hex}"
  recovery_window_in_days = 0
}

resource "aws_secretsmanager_secret_version" "app" {
  secret_id = aws_secretsmanager_secret.app.id
  secret_string = jsonencode({
    SOURCE_HOST            = aws_db_instance.source.address
    SOURCE_PORT            = "1433"
    SOURCE_DB              = "shop"
    SOURCE_USER            = "elt_admin"
    SOURCE_PASSWORD        = random_password.sql.result
    WAREHOUSE_KIND         = "redshift"
    WAREHOUSE_HOST         = aws_redshiftserverless_workgroup.this.endpoint[0].address
    WAREHOUSE_PORT         = "5439"
    WAREHOUSE_DB           = "warehouse"
    WAREHOUSE_USER         = "elt_admin"
    WAREHOUSE_PASSWORD     = random_password.redshift.result
    REDSHIFT_COPY_ROLE_ARN = aws_iam_role.redshift_copy.arn
    LAKE_BUCKET            = aws_s3_bucket.lake.bucket
    AIRFLOW_ADMIN_PASSWORD = random_password.ui.result
    GRAFANA_ADMIN_PASSWORD = random_password.ui.result
  })
}

resource "aws_cloudwatch_log_group" "airflow" {
  name              = "/${var.project}/airflow"
  retention_in_days = 1
}

resource "aws_cloudwatch_log_group" "redshift" {
  for_each          = toset(["userlog", "connectionlog"])
  name              = "/aws/redshift/serverless/${var.project}/${each.key}"
  retention_in_days = 1
}
