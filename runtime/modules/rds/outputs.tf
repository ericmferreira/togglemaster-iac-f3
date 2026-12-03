output "database_endpoints" {
  description = "Endpoints das instâncias RDS"

  value = {
    for key, database in aws_db_instance.database :
    key => database.endpoint
  }
}

output "database_addresses" {
  description = "Endereços DNS das instâncias RDS"

  value = {
    for key, database in aws_db_instance.database :
    key => database.address
  }
}

output "database_names" {
  description = "Nomes das bases PostgreSQL"

  value = {
    for key, database in aws_db_instance.database :
    key => database.db_name
  }
}

output "database_arns" {
  description = "ARNs das instâncias RDS"

  value = {
    for key, database in aws_db_instance.database :
    key => database.arn
  }
}

output "security_group_id" {
  description = "ID do Security Group do RDS"
  value       = aws_security_group.main.id
}

output "subnet_group_name" {
  description = "Nome do DB Subnet Group"
  value       = aws_db_subnet_group.main.name
}