# EKS CONTROL PLANE

output "eks_cluster_name" {
  description = "Nome do cluster EKS"
  value       = module.eks.cluster_name
}

output "eks_cluster_arn" {
  description = "ARN do cluster EKS"
  value       = module.eks.cluster_arn
}

output "eks_cluster_endpoint" {
  description = "Endpoint da API do Kubernetes"
  value       = module.eks.cluster_endpoint
}

output "eks_cluster_version" {
  description = "Versão do Kubernetes"
  value       = module.eks.cluster_version
}

output "eks_cluster_security_group_id" {
  description = "ID do Security Group do cluster EKS"
  value       = module.eks.cluster_security_group_id
}

# EKS MANAGED NODE GROUP

output "eks_node_group_name" {
  description = "Nome do Managed Node Group"
  value       = module.eks.node_group_name
}

output "eks_node_group_arn" {
  description = "ARN do Managed Node Group"
  value       = module.eks.node_group_arn
}

# DYNAMODB

output "dynamodb_table_name" {
  description = "Nome da tabela DynamoDB do Analytics Service"
  value       = module.dynamodb.table_name
}

output "dynamodb_table_arn" {
  description = "ARN da tabela DynamoDB do Analytics Service"
  value       = module.dynamodb.table_arn
}

output "dynamodb_table_id" {
  description = "Identificador da tabela DynamoDB"
  value       = module.dynamodb.table_id
}

# SQS

output "sqs_queue_name" {
  description = "Nome da fila SQS"
  value       = module.sqs.queue_name
}

output "sqs_queue_url" {
  description = "URL da fila SQS"
  value       = module.sqs.queue_url
}

output "sqs_queue_arn" {
  description = "ARN da fila SQS"
  value       = module.sqs.queue_arn
}

# RDS POSTGRESQL

output "rds_database_endpoints" {
  description = "Endpoints das instâncias RDS"
  value       = module.rds.database_endpoints
}

output "rds_database_addresses" {
  description = "Endereços DNS das instâncias RDS"
  value       = module.rds.database_addresses
}

output "rds_database_names" {
  description = "Nomes das bases PostgreSQL"
  value       = module.rds.database_names
}

output "rds_database_arns" {
  description = "ARNs das instâncias RDS"
  value       = module.rds.database_arns
}

output "rds_security_group_id" {
  description = "ID do Security Group do RDS"
  value       = module.rds.security_group_id
}

output "rds_subnet_group_name" {
  description = "Nome do DB Subnet Group"
  value       = module.rds.subnet_group_name
}

# ELASTICACHE REDIS

output "elasticache_replication_group_id" {
  description = "Identificador do ElastiCache Redis"
  value       = module.elasticache.replication_group_id
}

output "elasticache_replication_group_arn" {
  description = "ARN do ElastiCache Redis"
  value       = module.elasticache.replication_group_arn
}

output "elasticache_primary_endpoint_address" {
  description = "Endpoint primário do Redis"
  value       = module.elasticache.primary_endpoint_address
}

output "elasticache_port" {
  description = "Porta utilizada pelo Redis"
  value       = module.elasticache.port
}

output "elasticache_redis_url" {
  description = "URL de conexão TLS com o Redis"
  value       = module.elasticache.redis_url
}

output "elasticache_security_group_id" {
  description = "ID do Security Group do ElastiCache"
  value       = module.elasticache.security_group_id
}

output "elasticache_subnet_group_name" {
  description = "Nome do ElastiCache Subnet Group"
  value       = module.elasticache.subnet_group_name
}