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