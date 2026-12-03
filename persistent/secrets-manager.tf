# DATABASE SECRETS

resource "aws_secretsmanager_secret" "database" {
  for_each = var.database_secrets

  name        = each.value.name
  description = each.value.description

  recovery_window_in_days = 0

  tags = {
    Name = each.value.name
  }
}

# REDIS SECRET

resource "aws_secretsmanager_secret" "redis" {
  name        = "togglemaster/cache/redis"
  description = "Credencial Redis do Evaluation Service"

  recovery_window_in_days = 0

  tags = {
    Name = "togglemaster/cache/redis"
  }
}