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

  engine_lifecycle_support = "open-source-rds-extended-support-disabled"

  tags = {
    Name    = each.value.identifier
    Service = each.key
  }
}