resource "aws_vpc" "main" {
  #checkov:skip=CKV2_AWS_11:VPC Flow Logs intentionally omitted for the temporary academic environment to limit logging costs.
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name        = "ToggleMaster-VPC"
    Project     = "ToggleMaster-Fase3"
    Environment = "Runtime"
  }
}

resource "aws_default_security_group" "main" {
  vpc_id = aws_vpc.main.id

  ingress = []
  egress  = []

  tags = {
    Name = "ToggleMaster-SG-Default"
  }
}

resource "aws_subnet" "subnets" {
  for_each = var.subnets

  vpc_id                  = aws_vpc.main.id
  cidr_block              = each.value.cidr_block
  availability_zone       = each.value.availability_zone
  map_public_ip_on_launch = false

  tags = merge(
    each.value.tags,
    {
      Name = "ToggleMaster-Subnet-${each.key}"
    }
  )
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name        = "ToggleMaster-IGW"
    Project     = "ToggleMaster-Fase3"
    Environment = "Runtime"
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = {
    Name = "ToggleMaster-RT-Public"
  }
}

resource "aws_route_table_association" "public" {
  for_each = {
    for key, subnet in aws_subnet.subnets :
    key => subnet if var.subnets[key].public
  }

  subnet_id      = each.value.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "ToggleMaster-RT-Private"
  }
}

resource "aws_route_table_association" "private" {
  for_each = {
    for key, subnet in aws_subnet.subnets :
    key => subnet if !var.subnets[key].public
  }

  subnet_id      = each.value.id
  route_table_id = aws_route_table.private.id
}

resource "aws_eip" "nat" {
  domain = "vpc"

  tags = {
    Name        = "ToggleMaster-NAT-EIP"
    Project     = "ToggleMaster-Fase3"
    Environment = "Runtime"
  }
}

resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.subnets["public_a"].id

  depends_on = [
    aws_route_table_association.public
  ]

  tags = {
    Name        = "ToggleMaster-NAT"
    Project     = "ToggleMaster-Fase3"
    Environment = "Runtime"
  }
}

resource "aws_route" "private_nat" {
  route_table_id         = aws_route_table.private.id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.main.id
}