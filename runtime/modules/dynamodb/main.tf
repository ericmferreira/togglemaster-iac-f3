resource "aws_dynamodb_table" "main" {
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