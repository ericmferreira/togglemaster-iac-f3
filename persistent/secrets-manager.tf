# DATABASE SECRETS

resource "aws_secretsmanager_secret" "database" {
  #checkov:skip=CKV_AWS_149:Secret encryption uses the AWS-managed KMS key aws/secretsmanager.
  #checkov:skip=CKV2_AWS_57:Database credentials are regenerated during complete runtime reprovisioning. Scheduled rotation is outside the temporary academic environment scope.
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
  #checkov:skip=CKV_AWS_149:Secret encryption uses the AWS-managed KMS key aws/secretsmanager.
  #checkov:skip=CKV2_AWS_57:Redis authentication credentials are regenerated during complete runtime reprovisioning. Scheduled rotation is outside the temporary academic environment scope.
  name        = "togglemaster/cache/redis"
  description = "Credencial Redis do Evaluation Service"

  recovery_window_in_days = 0

  tags = {
    Name = "togglemaster/cache/redis"
  }
}