locals {
  database_log_groups = {
    for item in flatten([
      for key, database in var.databases : [
        for log_type in ["postgresql", "upgrade"] : {
          key        = "${key}-${log_type}"
          identifier = database.identifier
          log_type   = log_type
        }
      ]
    ]) : item.key => item
  }
}

resource "aws_cloudwatch_log_group" "database" {
  #checkov:skip=CKV_AWS_158:CloudWatch Logs provides default AES-256 encryption at rest.
  #checkov:skip=CKV_AWS_338:Seven-day log retention intentionally selected for the temporary academic environment.

  for_each = local.database_log_groups

  name              = "/aws/rds/instance/${each.value.identifier}/${each.value.log_type}"
  retention_in_days = 7

  tags = {
    Name = "${each.value.identifier}-${each.value.log_type}"
  }
}