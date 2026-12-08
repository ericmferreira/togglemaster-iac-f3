
output "ecr_repository_urls" {
  description = "URLs dos repositórios ECR"
  value = {
    for service, repository in aws_ecr_repository.microservices :
    service => repository.repository_url
  }
}

output "github_actions_ecr_publisher_role_arn" {
  description = "ARN da IAM Role utilizada pelo GitHub Actions para publicar imagens no ECR"

  value = aws_iam_role.github_actions_ecr_publisher.arn
}

# SECRETS MANAGER

output "database_secret_arns" {
  description = "ARNs dos Secrets dos bancos PostgreSQL"

  value = {
    for key, secret in aws_secretsmanager_secret.database :
    key => secret.arn
  }
}

output "database_secret_names" {
  description = "Nomes dos Secrets dos bancos PostgreSQL"

  value = {
    for key, secret in aws_secretsmanager_secret.database :
    key => secret.name
  }
}

output "redis_secret_arn" {
  description = "ARN do Secret utilizado pelo ElastiCache Redis"
  value       = aws_secretsmanager_secret.redis.arn
}

output "redis_secret_name" {
  description = "Nome do Secret utilizado pelo ElastiCache Redis"
  value       = aws_secretsmanager_secret.redis.name
}

# APPLICATION SECRETS

output "application_secret_arns" {
  description = "ARNs dos Secrets das aplicações Auth e Evaluation"

  value = {
    auth       = aws_secretsmanager_secret.auth.arn
    evaluation = aws_secretsmanager_secret.evaluation.arn
  }
}

output "application_secret_names" {
  description = "Nomes dos Secrets das aplicações Auth e Evaluation"

  value = {
    auth       = aws_secretsmanager_secret.auth.name
    evaluation = aws_secretsmanager_secret.evaluation.name
  }
}
