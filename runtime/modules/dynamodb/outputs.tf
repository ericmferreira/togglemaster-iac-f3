output "table_name" {
  description = "Nome da tabela DynamoDB"
  value       = aws_dynamodb_table.main.name
}

output "table_arn" {
  description = "ARN da tabela DynamoDB"
  value       = aws_dynamodb_table.main.arn
}

output "table_id" {
  description = "Identificador da tabela DynamoDB"
  value       = aws_dynamodb_table.main.id
}