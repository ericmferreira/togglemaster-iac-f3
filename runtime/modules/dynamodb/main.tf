resource "aws_dynamodb_table" "main" {
  #checkov:skip=CKV_AWS_28:Point-in-time recovery is not required for disposable analytics data in the temporary academic environment.
  #checkov:skip=CKV_AWS_119:DynamoDB provides default AES-256 encryption at rest using an AWS-owned key.
  name         = var.table_name
  billing_mode = var.billing_mode
  hash_key     = var.partition_key

  deletion_protection_enabled = var.deletion_protection_enabled

  attribute {
    name = var.partition_key
    type = var.partition_key_type
  }

  point_in_time_recovery {
    enabled = var.point_in_time_recovery_enabled
  }

  tags = {
    Name = var.table_name
  }
}