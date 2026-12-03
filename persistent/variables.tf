variable "aws_region" {
  description = "Região AWS onde os recursos serão provisionados"
  type        = string
  default     = "us-east-2"
}

variable "enable_ecr" {
  description = "Habilita a criação dos repositórios ECR"
  type        = bool
  default     = true
}

variable "ecr_repositories" {
  description = "Lista de repositórios ECR dos microserviços"
  type        = set(string)

  default = [
    "auth-service",
    "flag-service",
    "targeting-service",
    "evaluation-service",
    "analytics-service"
  ]
}

# SECRETS MANAGER

variable "database_secrets" {
  description = "Secrets utilizados pelos bancos PostgreSQL"

  type = map(object({
    name        = string
    description = string
  }))

  default = {
    auth = {
      name        = "togglemaster/database/auth"
      description = "Credenciais PostgreSQL do Auth Service"
    }

    flag = {
      name        = "togglemaster/database/flag"
      description = "Credenciais PostgreSQL do Flag Service"
    }

    targeting = {
      name        = "togglemaster/database/targeting"
      description = "Credenciais PostgreSQL do Targeting Service"
    }
  }
}