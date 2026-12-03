output "eks_cluster_role_arn" {
  description = "ARN da IAM Role utilizada pelo EKS Cluster"
  value       = aws_iam_role.eks_cluster.arn
}

output "eks_node_role_arn" {
  description = "ARN da IAM Role utilizada pelos EKS Worker Nodes"
  value       = aws_iam_role.eks_nodes.arn
}

output "vpc_cni_role_arn" {
  description = "ARN da IAM Role utilizada pelos VPC CNI Worker Nodes"
  value       = aws_iam_role.vpc_cni.arn
}

output "aws_load_balancer_controller_role_arn" {
  description = "ARN da IAM Role utilizada pelos AWS Load Balancer Controller"
  value       = aws_iam_role.aws_load_balancer_controller.arn
}

output "external_secrets_role_arn" {
  description = "ARN da IAM Role utilizada pelos External Secrets"
  value       = aws_iam_role.external_secrets.arn
}

output "evaluation_service_role_arn" {
  description = "ARN da IAM Role utilizada pelos Evaluation Service"
  value       = aws_iam_role.evaluation_service.arn
}

output "analytics_service_role_arn" {
  description = "ARN da IAM Role utilizada pelos Analytics Service"
  value       = aws_iam_role.analytics_service.arn
}

output "keda_operator_role_arn" {
  description = "ARN da IAM Role utilizada pelos Keda Operator"
  value       = aws_iam_role.keda_operator.arn
}