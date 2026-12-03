# GLOBAL
variable "aws_region" {
  description = "Região AWS onde os recursos serão provisionados"
  type        = string
  default     = "us-east-2"
}

# NETWORK
variable "vpc_cidr" {
  description = "CIDR da VPC ToggleMaster-Fase3"
  type        = string
  default     = "10.0.0.0/16"
}

variable "subnets" {
  description = "Configuração das subnets públicas e privadas"

  type = map(object({
    cidr_block        = string
    availability_zone = string
    public            = bool
    tags              = map(string)
  }))

  default = {
    public_a = {
      cidr_block        = "10.0.10.0/24"
      availability_zone = "us-east-2a"
      public            = true
      tags = {
        "kubernetes.io/role/elb" = "1"
      }
    }

    public_b = {
      cidr_block        = "10.0.20.0/24"
      availability_zone = "us-east-2b"
      public            = true
      tags = {
        "kubernetes.io/role/elb" = "1"
      }
    }

    private_a = {
      cidr_block        = "10.0.100.0/24"
      availability_zone = "us-east-2a"
      public            = false
      tags = {
        "kubernetes.io/role/internal-elb" = "1"
      }
    }

    private_b = {
      cidr_block        = "10.0.200.0/24"
      availability_zone = "us-east-2b"
      public            = false
      tags = {
        "kubernetes.io/role/internal-elb" = "1"
      }
    }
  }
}

# EKS
variable "eks_cluster_name" {
  description = "Nome do cluster EKS"
  type        = string
  default     = "togglemaster-eks"
}

variable "eks_cluster_version" {
  description = "Versão do Kubernetes utilizada pelo EKS"
  type        = string
  default     = "1.36"
}

variable "eks_public_access_cidrs" {
  description = "CIDRs autorizados a acessar a API pública do EKS"
  type        = list(string)
}

# EKS MANAGED NODE GROUP

variable "eks_node_instance_types" {
  description = "Tipos de instâncias dos worker nodes"
  type        = list(string)
  default     = ["m7i-flex.large"]
}

variable "eks_node_capacity_type" {
  description = "Tipo de capacidade dos worker nodes"
  type        = string
  default     = "ON_DEMAND"
}

variable "eks_node_disk_size" {
  description = "Tamanho do disco dos worker nodes em GiB"
  type        = number
  default     = 30
}

variable "eks_node_min_size" {
  description = "Quantidade mínima de worker nodes"
  type        = number
  default     = 2
}

variable "eks_node_desired_size" {
  description = "Quantidade desejada de worker nodes"
  type        = number
  default     = 2
}

variable "eks_node_max_size" {
  description = "Quantidade máxima de worker nodes"
  type        = number
  default     = 3
}

# DYNAMODB

variable "dynamodb_table_name" {
  description = "Nome da tabela DynamoDB do Analytics Service"
  type        = string
  default     = "ToggleMasterAnalytics"
}

variable "dynamodb_billing_mode" {
  description = "Modelo de cobrança do DynamoDB"
  type        = string
  default     = "PAY_PER_REQUEST"
}

variable "dynamodb_partition_key" {
  description = "Chave de particionamento da tabela"
  type        = string
  default     = "event_id"
}

variable "dynamodb_partition_key_type" {
  description = "Tipo da chave de particionamento"
  type        = string
  default     = "S"
}

variable "dynamodb_deletion_protection_enabled" {
  description = "Proteção contra exclusão da tabela"
  type        = bool
  default     = false
}

variable "dynamodb_point_in_time_recovery_enabled" {
  description = "Recuperação point-in-time da tabela"
  type        = bool
  default     = false
}

# SQS

variable "sqs_queue_name" {
  description = "Nome da fila SQS do Analytics Service"
  type        = string
  default     = "analytics-queue"
}

variable "sqs_visibility_timeout_seconds" {
  description = "Tempo de invisibilidade das mensagens"
  type        = number
  default     = 60
}

variable "sqs_message_retention_seconds" {
  description = "Tempo de retenção das mensagens"
  type        = number
  default     = 345600
}

variable "sqs_receive_wait_time_seconds" {
  description = "Tempo de espera para recebimento de mensagens"
  type        = number
  default     = 20
}

# RDS POSTGRESQL

variable "rds_name_prefix" {
  description = "Prefixo dos recursos RDS"
  type        = string
  default     = "togglemaster"
}

variable "rds_engine_version" {
  description = "Versão do PostgreSQL"
  type        = string
  default     = "16.16"
}

variable "rds_instance_class" {
  description = "Classe das instâncias RDS"
  type        = string
  default     = "db.t4g.micro"
}

variable "rds_allocated_storage" {
  description = "Armazenamento por instância em GiB"
  type        = number
  default     = 20
}

variable "rds_storage_type" {
  description = "Tipo de armazenamento do RDS"
  type        = string
  default     = "gp3"
}

variable "rds_databases" {
  description = "Configuração dos bancos PostgreSQL"

  type = map(object({
    identifier          = string
    db_name             = string
    username            = string
    credentials_version = number
  }))

  default = {
    auth = {
      identifier          = "togglemaster-auth-db"
      db_name             = "auth_db"
      username            = "auth_admin"
      credentials_version = 1
    }

    flag = {
      identifier          = "togglemaster-flag-db"
      db_name             = "flags_db"
      username            = "flag_admin"
      credentials_version = 1
    }

    targeting = {
      identifier          = "togglemaster-targeting-db"
      db_name             = "targeting_db"
      username            = "targeting_admin"
      credentials_version = 1
    }
  }
}

# ELASTICACHE REDIS

variable "elasticache_name_prefix" {
  description = "Prefixo dos recursos ElastiCache"
  type        = string
  default     = "togglemaster"
}

variable "elasticache_engine_version" {
  description = "Versão do Redis"
  type        = string
  default     = "7.1"
}

variable "elasticache_node_type" {
  description = "Classe do node ElastiCache"
  type        = string
  default     = "cache.t4g.micro"
}

variable "elasticache_parameter_group_name" {
  description = "Parameter Group utilizado pelo Redis"
  type        = string
  default     = "default.redis7"
}

variable "elasticache_port" {
  description = "Porta utilizada pelo Redis"
  type        = number
  default     = 6379
}