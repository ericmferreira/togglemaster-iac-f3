variable "table_name" {
  description = "Nome da tabela DynamoDB"
  type        = string
}

variable "billing_mode" {
  description = "Modelo de cobrança da tabela DynamoDB"
  type        = string
}

variable "partition_key" {
  description = "Chave de particionamento da tabela"
  type        = string
}

variable "partition_key_type" {
  description = "Tipo de dado da chave de particionamento"
  type        = string
}

variable "deletion_protection_enabled" {
  description = "Habilita proteção contra exclusão da tabela"
  type        = bool
}

variable "point_in_time_recovery_enabled" {
  description = "Habilita recuperação point-in-time"
  type        = bool
}