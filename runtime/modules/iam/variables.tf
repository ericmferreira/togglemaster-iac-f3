variable "database_secret_arns" {
  description = "ARNs dos Secrets utilizados pelo External Secrets Operator"
  type        = map(string)
}