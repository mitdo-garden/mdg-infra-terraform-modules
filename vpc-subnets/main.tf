# One environment's public and private subnets inside the shared VPC (see the vpc module).
terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
  }
}

data "aws_vpc" "this" {
  tags = { Name = "${var.vpc_name}-vpc" }
}

data "aws_route_table" "public" {
  vpc_id = data.aws_vpc.this.id
  tags   = { Name = "${var.vpc_name}-public" }
}

data "aws_route_table" "private" {
  vpc_id = data.aws_vpc.this.id
  tags   = { Name = "${var.vpc_name}-private" }
}

data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  tags = {
    Project   = var.vpc_name
    ManagedBy = "terraform"
    Env       = var.env
  }
}

resource "aws_subnet" "public" {
  count = length(var.public_netnums)

  vpc_id                  = data.aws_vpc.this.id
  cidr_block              = cidrsubnet(data.aws_vpc.this.cidr_block, 8, var.public_netnums[count.index])
  availability_zone       = data.aws_availability_zones.available.names[count.index]
  map_public_ip_on_launch = true

  tags = merge(local.tags, {
    Name = "${var.vpc_name}-${var.env}-public-${data.aws_availability_zones.available.names[count.index]}"
    Tier = "public"
  })
}

resource "aws_subnet" "private" {
  count = length(var.private_netnums)

  vpc_id            = data.aws_vpc.this.id
  cidr_block        = cidrsubnet(data.aws_vpc.this.cidr_block, 8, var.private_netnums[count.index])
  availability_zone = data.aws_availability_zones.available.names[count.index]

  tags = merge(local.tags, {
    Name = "${var.vpc_name}-${var.env}-private-${data.aws_availability_zones.available.names[count.index]}"
    Tier = "private"
  })
}

resource "aws_route_table_association" "public" {
  count = length(var.public_netnums)

  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = data.aws_route_table.public.id
}

resource "aws_route_table_association" "private" {
  count = length(var.private_netnums)

  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = data.aws_route_table.private.id
}
