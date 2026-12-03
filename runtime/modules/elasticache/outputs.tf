output "replication_group_id" {
  description = "Identificador do ElastiCache Redis"
  value       = aws_elasticache_replication_group.main.id
}

output "replication_group_arn" {
  description = "ARN do ElastiCache Redis"
  value       = aws_elasticache_replication_group.main.arn
}

output "primary_endpoint_address" {
  description = "Endpoint primário do Redis"
  value       = aws_elasticache_replication_group.main.primary_endpoint_address
}

output "port" {
  description = "Porta do Redis"
  value       = aws_elasticache_replication_group.main.port
}

output "redis_url" {
  description = "URL de conexão TLS com o Redis"

  value = format(
    "rediss://%s:%d",
    aws_elasticache_replication_group.main.primary_endpoint_address,
    aws_elasticache_replication_group.main.port
  )
}

output "security_group_id" {
  description = "ID do Security Group do ElastiCache"
  value       = aws_security_group.main.id
}

output "subnet_group_name" {
  description = "Nome do ElastiCache Subnet Group"
  value       = aws_elasticache_subnet_group.main.name
}