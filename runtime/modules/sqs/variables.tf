variable "queue_name" {
  description = "Nome da fila SQS"
  type        = string
}

variable "visibility_timeout_seconds" {
  description = "Tempo de invisibilidade das mensagens"
  type        = number
}

variable "message_retention_seconds" {
  description = "Tempo de retenção das mensagens"
  type        = number
}

variable "receive_wait_time_seconds" {
  description = "Tempo de espera para recebimento de mensagens"
  type        = number
}