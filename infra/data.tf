resource "aws_db_subnet_group" "this" {
  name       = var.project
  subnet_ids = aws_subnet.public[*].id
}

# Source: RDS for SQL Server Express (smallest class, no backups, not public).
resource "aws_db_instance" "source" {
  identifier                 = var.project
  engine                     = "sqlserver-ex"
  engine_version             = "16.00.4325.4.v1"
  instance_class             = "db.t3.small"
  license_model              = "license-included"
  allocated_storage          = 20
  storage_type               = "gp2"
  username                   = "elt_admin"
  password                   = random_password.sql.result
  db_subnet_group_name       = aws_db_subnet_group.this.name
  vpc_security_group_ids     = [aws_security_group.data.id]
  publicly_accessible        = false
  multi_az                   = false
  backup_retention_period    = 0
  skip_final_snapshot        = true
  deletion_protection        = false
  apply_immediately          = true
  auto_minor_version_upgrade = false
}

resource "aws_iam_role" "redshift_copy" {
  name = "${var.project}-redshift-copy"
  assume_role_policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [{ Effect = "Allow", Principal = { Service = "redshift.amazonaws.com" }, Action = "sts:AssumeRole" }]
  })
}

resource "aws_iam_role_policy" "redshift_copy" {
  name = "read-lake"
  role = aws_iam_role.redshift_copy.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["s3:GetObject", "s3:GetBucketLocation", "s3:ListBucket"]
      Resource = [aws_s3_bucket.lake.arn, "${aws_s3_bucket.lake.arn}/*"]
    }]
  })
}

resource "aws_redshiftserverless_namespace" "this" {
  namespace_name      = var.project
  db_name             = "warehouse"
  admin_username      = "elt_admin"
  admin_user_password = random_password.redshift.result
  iam_roles           = [aws_iam_role.redshift_copy.arn]
  log_exports         = ["userlog", "connectionlog"]
  depends_on          = [aws_cloudwatch_log_group.redshift]
}

# Smallest base capacity (8 RPU), private, reachable only from the Airflow host.
resource "aws_redshiftserverless_workgroup" "this" {
  namespace_name      = aws_redshiftserverless_namespace.this.namespace_name
  workgroup_name      = var.project
  base_capacity       = 8
  publicly_accessible = false
  subnet_ids          = aws_subnet.public[*].id
  security_group_ids  = [aws_security_group.data.id]
}
