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