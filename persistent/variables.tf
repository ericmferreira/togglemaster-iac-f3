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