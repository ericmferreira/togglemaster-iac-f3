variable "cluster_name" {
  description = "Nome do cluster EKS"
  type        = string
}

variable "cluster_version" {
  description = "Versão do Kubernetes utilizada pelo EKS"
  type        = string
}

variable "cluster_role_arn" {
  description = "ARN da IAM Role utilizada pelo EKS Control Plane"
  type        = string
}

variable "private_subnet_ids" {
  description = "IDs das subnets privadas utilizadas pelo EKS"
  type        = list(string)
}

variable "public_access_cidrs" {
  description = "CIDRs autorizados a acessar o endpoint público do EKS"
  type        = list(string)
}