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

  snapshot_retention_limit = 0
  apply_immediately        = true

  tags = {
    Name    = "${var.name_prefix}-redis"
    Service = "evaluation-service"
  }
}