output "vpc_id" {
  description = "ID da VPC ToggleMaster-Fase3"
  value       = aws_vpc.main.id
}

output "subnet_ids" {
  description = "IDs das subnets públicas e privadas"
  value       = [for subnet in aws_subnet.subnets : subnet.id]
}