# ELASTICACHE SUBNET GROUP

resource "aws_elasticache_subnet_group" "main" {
  name       = "${var.name_prefix}-redis-subnet-group"
  subnet_ids = var.private_subnet_ids

  tags = {
    Name = "${var.name_prefix}-redis-subnet-group"
  }
}

# ELASTICACHE SECURITY GROUP

resource "aws_security_group" "main" {
  name        = "${var.name_prefix}-redis-sg"
  description = "Allow Redis connections from EKS"
  vpc_id      = var.vpc_id

  ingress {
    description     = "Redis from EKS"
    from_port       = var.port
    to_port         = var.port
    protocol        = "tcp"
    security_groups = [var.eks_cluster_security_group_id]
  }

  tags = {
    Name = "${var.name_prefix}-redis-sg"
  }
}

# ELASTICACHE REDIS

resource "aws_elasticache_replication_group" "main" {
  #checkov:skip=CKV_AWS_191:Encryption at rest is enabled using the default AWS-managed encryption key.
  #checkov:skip=CKV2_AWS_50:Single-node deployment intentionally selected to minimize costs in the temporary academic environment.
  #checkov:skip=CKV_AWS_31:Redis authentication is configured using auth_token_wo and TLS is enforced. Write-only credentials prevent token persistence in Terraform state.
  replication_group_id = "${var.name_prefix}-redis"
  description          = "Redis cache for Evaluation Service"

  engine               = "redis"
  engine_version       = var.engine_version
  node_type            = var.node_type
  parameter_group_name = var.parameter_group_name

  port               = var.port
  num_cache_clusters = 1

  subnet_group_name = aws_elasticache_subnet_group.main.name
  security_group_ids = [
    aws_security_group.main.id
  ]

  automatic_failover_enabled = false
  multi_az_enabled           = false

  at_rest_encryption_enabled = true
  transit_encryption_enabled = true
  transit_encryption_mode    = "required"

  auth_token_wo = jsondecode(
    ephemeral.aws_secretsmanager_secret_version.redis.secret_string
  ).auth_token

  auth_token_wo_version      = var.credentials_version
  auth_token_update_strategy = "SET"

  snapshot_retention_limit = 0
  apply_immediately        = true

  tags = {
    Name    = "${var.name_prefix}-redis"
    Service = "evaluation-service"
  }
}