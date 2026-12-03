output "vpc_id" {
  description = "ID da VPC ToggleMaster-Fase3"
  value       = aws_vpc.main.id
}

output "subnet_ids" {
  description = "IDs das subnets públicas e privadas"
  value       = [for subnet in aws_subnet.subnets : subnet.id]
}

output "public_subnet_ids" {
  description = "IDs das subnets públicas"
  value = [
    for key, subnet in aws_subnet.subnets :
    subnet.id if var.subnets[key].public
  ]
}

output "private_subnet_ids" {
  description = "IDs das subnets privadas"
  value = [
    for key, subnet in aws_subnet.subnets :
    subnet.id if !var.subnets[key].public
  ]
}