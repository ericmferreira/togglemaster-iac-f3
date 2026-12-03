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

# MANAGED NODE GROUP

variable "node_role_arn" {
  description = "ARN da IAM Role dos worker nodes"
  type        = string
}

variable "node_instance_types" {
  description = "Tipos de instâncias EC2 dos worker nodes"
  type        = list(string)
}

variable "node_capacity_type" {
  description = "Tipo de capacidade dos worker nodes"
  type        = string
}

variable "node_disk_size" {
  description = "Tamanho do disco dos worker nodes em GiB"
  type        = number
}

variable "node_min_size" {
  description = "Quantidade mínima de worker nodes"
  type        = number
}

variable "node_desired_size" {
  description = "Quantidade desejada de worker nodes"
  type        = number
}

variable "node_max_size" {
  description = "Quantidade máxima de worker nodes"
  type        = number
}

# EKS MANAGED ADD-ONS

variable "vpc_cni_role_arn" {
  description = "ARN da IAM Role utilizada pelo Amazon VPC CNI"
  type        = string
}