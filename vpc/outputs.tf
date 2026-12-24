output "vpc_id" {
  value = aws_vpc.this.id
}

output "vpc_cidr" {
  value = aws_vpc.this.cidr_block
}

output "public_subnet_ids" {
  description = "Public subnet IDs keyed by env"
  value = {
    for env in var.envs :
    env => [for az_index in range(var.az_count) : aws_subnet.public["${env}-${az_index}"].id]
  }
}

output "private_subnet_ids" {
  description = "Private subnet IDs keyed by env"
  value = {
    for env in var.envs :
    env => [for az_index in range(var.az_count) : aws_subnet.private["${env}-${az_index}"].id]
  }
}
