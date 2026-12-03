ephemeral "random_password" "redis" {
  length      = 32
  special     = false
  min_upper   = 1
  min_lower   = 1
  min_numeric = 1
}

resource "aws_secretsmanager_secret_version" "redis" {
  secret_id = var.redis_secret_arn

  secret_string_wo = jsonencode({
    auth_token = ephemeral.random_password.redis.result
  })

  secret_string_wo_version = var.credentials_version
}

ephemeral "aws_secretsmanager_secret_version" "redis" {
  secret_id  = var.redis_secret_arn
  version_id = aws_secretsmanager_secret_version.redis.version_id
}