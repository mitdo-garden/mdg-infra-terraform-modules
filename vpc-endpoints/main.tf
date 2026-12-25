# VPC endpoints: reach services without going through the NAT gateway.
# Types: Gateway (s3, dynamodb; free), Interface and GatewayLoadBalancer (billed per hour per subnet).
terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
  }
}

data "aws_region" "this" {}

data "aws_vpc" "this" {
  id = var.vpc_id
}

locals {
  tags = {
    Project   = var.name
    ManagedBy = "terraform"
  }
}

resource "aws_security_group" "interface" {
  count = anytrue([for e in var.endpoints : e.type == "Interface"]) ? 1 : 0

  name        = "${var.name}-vpc-endpoints"
  description = "Traffic from inside the VPC to the interface endpoints"
  vpc_id      = var.vpc_id

  dynamic "ingress" {
    for_each = toset(var.interface_ports)

    content {
      from_port   = ingress.value
      to_port     = ingress.value
      protocol    = "tcp"
      cidr_blocks = [data.aws_vpc.this.cidr_block]
    }
  }

  tags = merge(local.tags, { Name = "${var.name}-vpc-endpoints" })
}

resource "aws_vpc_endpoint" "this" {
  for_each = var.endpoints

  vpc_id            = var.vpc_id
  vpc_endpoint_type = each.value.type
  # an AWS service by short name, or any other service by its full name
  service_name = each.value.service_name != null ? each.value.service_name : "com.amazonaws.${data.aws_region.this.name}.${each.value.service}"

  service_region     = each.value.region
  route_table_ids    = each.value.type == "Gateway" ? var.route_table_ids : null
  subnet_ids         = each.value.type == "Gateway" ? null : (each.value.subnet_ids != null ? each.value.subnet_ids : var.subnet_ids)
  security_group_ids = each.value.type == "Interface" ? [aws_security_group.interface[0].id] : null
  # on by default for AWS services only
  private_dns_enabled = each.value.type == "Interface" ? coalesce(each.value.private_dns, each.value.service != null) : null

  tags = merge(local.tags, { Name = "${var.name}-${each.key}" })
}
