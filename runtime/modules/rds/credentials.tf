# EPHEMERAL DATABASE PASSWORDS

ephemeral "random_password" "database" {
  for_each = var.databases

  length  = 32
  special = false

  min_upper   = 1
  min_lower   = 1
  min_numeric = 1
}

# SECRETS MANAGER SECRET VERSIONS

resource "aws_secretsmanager_secret_version" "database" {
  for_each = var.databases

  secret_id = var.database_secret_arns[each.key]

  secret_string_wo = jsonencode({
    username = each.value.username
    password = ephemeral.random_password.database[each.key].result
    dbname   = each.value.db_name
  })

  secret_string_wo_version = each.value.credentials_version
}

# EPHEMERAL SECRET RETRIEVAL

ephemeral "aws_secretsmanager_secret_version" "database" {
  for_each = var.databases

  secret_id  = aws_secretsmanager_secret_version.database[each.key].secret_id
  version_id = aws_secretsmanager_secret_version.database[each.key].version_id
}