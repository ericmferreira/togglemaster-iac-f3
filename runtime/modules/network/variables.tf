variable "vpc_cidr" {
  type = string
}

variable "subnets" {
  type = map(object({
    cidr_block        = string
    availability_zone = string
    public            = bool
    tags              = map(string)
  }))
}

