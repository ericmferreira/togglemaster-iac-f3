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