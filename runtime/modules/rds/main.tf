# RDS DB SUBNET GROUP

resource "aws_db_subnet_group" "main" {
  name       = "${var.name_prefix}-rds-subnet-group"
  subnet_ids = var.private_subnet_ids

  tags = {
    Name = "${var.name_prefix}-rds-subnet-group"
  }
}

# RDS SECURITY GROUP

resource "aws_security_group" "main" {
  name        = "${var.name_prefix}-rds-sg"
  description = "Allow PostgreSQL connections from EKS"
  vpc_id      = var.vpc_id

  ingress {
    description     = "PostgreSQL from EKS"
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [var.eks_cluster_security_group_id]
  }

  tags = {
    Name = "${var.name_prefix}-rds-sg"
  }
}

# RDS POSTGRESQL INSTANCES

resource "aws_db_instance" "database" {
  #checkov:skip=CKV_AWS_118:Enhanced Monitoring omitted to limit monitoring costs in the temporary academic environment.
  #checkov:skip=CKV_AWS_157:Single-AZ deployment intentionally selected to minimize infrastructure costs.
  #checkov:skip=CKV_AWS_161:Database authentication uses credentials managed through AWS Secrets Manager.
  #checkov:skip=CKV_AWS_293:Deletion protection disabled to support controlled infrastructure teardown.
  #checkov:skip=CKV_AWS_133:Automated backups disabled because the academic environment contains disposable data.
  #checkov:skip=CKV_AWS_353:Performance Insights omitted to limit monitoring overhead in the academic environment.
  #checkov:skip=CKV2_AWS_30:Full SQL query logging omitted to limit log volume and avoid exposing sensitive query data.

  for_each = var.databases

  identifier = each.value.identifier

  engine         = "postgres"
  engine_version = var.engine_version
  instance_class = var.instance_class

  allocated_storage = var.allocated_storage
  storage_type      = var.storage_type
  storage_encrypted = true

  db_name  = each.value.db_name
  username = each.value.username

  password_wo = jsondecode(
    ephemeral.aws_secretsmanager_secret_version.database[each.key].secret_string
  ).password

  password_wo_version = each.value.credentials_version

  manage_master_user_password = false

  port = 5432

  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [aws_security_group.main.id]

  publicly_accessible = false
  multi_az            = false

  backup_retention_period    = 0
  auto_minor_version_upgrade = true
  deletion_protection        = false
  skip_final_snapshot        = true
  apply_immediately          = true

  copy_tags_to_snapshot = true

  enabled_cloudwatch_logs_exports = [
    "postgresql",
    "upgrade"
  ]

  engine_lifecycle_support = "open-source-rds-extended-support-disabled"

  depends_on = [
    aws_cloudwatch_log_group.database
  ]

  tags = {
    Name    = each.value.identifier
    Service = each.key
  }
}