# NETWORKING

variable "name_prefix" {
  description = "Prefixo utilizado nos recursos RDS"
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

# RDS CONFIGURATION

variable "engine_version" {
  description = "Versão do PostgreSQL"
  type        = string
}

variable "instance_class" {
  description = "Classe das instâncias RDS"
  type        = string
}

variable "allocated_storage" {
  description = "Armazenamento alocado por instância em GiB"
  type        = number
}

variable "storage_type" {
  description = "Tipo de armazenamento das instâncias RDS"
  type        = string
}

# DATABASE CONFIGURATION

variable "databases" {
  description = "Configuração dos bancos PostgreSQL"

  type = map(object({
    identifier          = string
    db_name             = string
    username            = string
    credentials_version = number
  }))
}

# SECRETS MANAGER

variable "database_secret_arns" {
  description = "ARNs dos Secrets persistentes dos bancos"
  type        = map(string)
}