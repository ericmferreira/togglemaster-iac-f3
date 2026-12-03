# NETWORKING

variable "name_prefix" {
  description = "Prefixo utilizado nos recursos ElastiCache"
  type        = string
}

variable "vpc_id" {
  description = "ID da VPC"
  type        = string
}

variable "private_subnet_ids" {
  description = "IDs das subnets privadas"
  type        = list(string)
}

variable "eks_cluster_security_group_id" {
  description = "Security Group do cluster EKS"
  type        = string
}

# ELASTICACHE CONFIGURATION

variable "engine_version" {
  description = "Versão do Redis"
  type        = string
}

variable "node_type" {
  description = "Classe do node ElastiCache"
  type        = string
}

variable "parameter_group_name" {
  description = "Parameter Group utilizado pelo Redis"
  type        = string
}

variable "port" {
  description = "Porta utilizada pelo Redis"
  type        = number
}

variable "redis_secret_arn" {
  description = "ARN do Secret utilizado para armazenar o token Redis"
  type        = string
}

variable "credentials_version" {
  description = "Versão da credencial utilizada pelo Redis"
  type        = number
  default     = 1
}