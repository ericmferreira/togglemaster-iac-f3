
variable "database_secret_arns" {
  description = "ARNs dos Secrets utilizados pelo External Secrets Operator"
  type        = map(string)
}

variable "sqs_queue_arn" {
  description = "ARN da fila SQS utilizada pelo ToggleMaster"
  type        = string
}

variable "dynamodb_table_arn" {
  description = "ARN da tabela DynamoDB do Analytics Service"
  type        = string
}

variable "redis_secret_arn" {
  description = "ARN do Secret utilizado pelo ElastiCache Redis"
  type        = string
}

variable "application_secret_arns" {
  description = "ARNs dos Secrets das aplicações Auth e Evaluation"
  type        = map(string)
}
