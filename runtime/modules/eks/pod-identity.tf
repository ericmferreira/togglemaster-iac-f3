# EKS POD IDENTITY ASSOCIATIONS

# EXTERNAL SECRETS OPERATOR
resource "aws_eks_pod_identity_association" "external_secrets" {
  cluster_name    = aws_eks_cluster.main.name
  namespace       = "external-secrets"
  service_account = "external-secrets"
  role_arn        = var.external_secrets_role_arn
}

# AWS LOAD BALANCER CONTROLLER
resource "aws_eks_pod_identity_association" "aws_load_balancer_controller" {
  cluster_name    = aws_eks_cluster.main.name
  namespace       = "kube-system"
  service_account = "aws-load-balancer-controller"
  role_arn        = var.aws_load_balancer_controller_role_arn
}

# EVALUATION SERVICE
resource "aws_eks_pod_identity_association" "evaluation_service" {
  cluster_name    = aws_eks_cluster.main.name
  namespace       = "togglemaster"
  service_account = "evaluation-service"
  role_arn        = var.evaluation_service_role_arn
}

# ANALYTICS SERVICE
resource "aws_eks_pod_identity_association" "analytics_service" {
  cluster_name    = aws_eks_cluster.main.name
  namespace       = "togglemaster"
  service_account = "analytics-service"
  role_arn        = var.analytics_service_role_arn
}

# KEDA OPERATOR
resource "aws_eks_pod_identity_association" "keda_operator" {
  cluster_name    = aws_eks_cluster.main.name
  namespace       = "keda"
  service_account = "keda-operator"
  role_arn        = var.keda_operator_role_arn
}