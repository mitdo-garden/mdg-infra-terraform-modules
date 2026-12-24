terraform {
  required_providers {
    aws = {
      source                = "hashicorp/aws"
      configuration_aliases = [aws]
    }
  }
}

data "aws_availability_zones" "available" {
  provider = aws
  state    = "available"
}

locals {
  azs = slice(data.aws_availability_zones.available.names, 0, var.az_count)

  # One public and one private subnet per env per AZ.
  # Public /24s start at offset 0. Private /24s start at offset 10.
  # dev (index 0), 2 AZs: public 10.x.0.0/24 and 10.x.1.0/24, private 10.x.10.0/24 and 10.x.11.0/24.
  # prd (index 1), 2 AZs: public 10.x.2.0/24 and 10.x.3.0/24, private 10.x.12.0/24 and 10.x.13.0/24.
  subnets = {
    for pair in setproduct(var.envs, range(var.az_count)) :
    "${pair[0]}-${pair[1]}" => {
      env       = pair[0]
      env_index = index(var.envs, pair[0])
      az_index  = pair[1]
      az        = local.azs[pair[1]]
    }
  }

  common_tags = {
    Project   = "mdg"
    ManagedBy = "terraform"
  }
}

resource "aws_vpc" "this" {
  provider = aws

  cidr_block           = var.cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(local.common_tags, {
    Name = "${var.name}-vpc"
  })
}

resource "aws_internet_gateway" "this" {
  provider = aws
  vpc_id   = aws_vpc.this.id

  tags = merge(local.common_tags, {
    Name = "${var.name}-igw"
  })
}

resource "aws_subnet" "public" {
  provider = aws
  for_each = local.subnets

  vpc_id                  = aws_vpc.this.id
  cidr_block              = cidrsubnet(var.cidr, 8, each.value.env_index * var.az_count + each.value.az_index)
  availability_zone       = each.value.az
  map_public_ip_on_launch = true

  tags = merge(local.common_tags, {
    Name = "${var.name}-${each.value.env}-public-${each.value.az}"
    Env  = each.value.env
    Tier = "public"
  })
}

resource "aws_subnet" "private" {
  provider = aws
  for_each = local.subnets

  vpc_id            = aws_vpc.this.id
  cidr_block        = cidrsubnet(var.cidr, 8, 10 + each.value.env_index * var.az_count + each.value.az_index)
  availability_zone = each.value.az

  tags = merge(local.common_tags, {
    Name = "${var.name}-${each.value.env}-private-${each.value.az}"
    Env  = each.value.env
    Tier = "private"
  })
}

resource "aws_eip" "nat" {
  provider = aws
  domain   = "vpc"

  tags = merge(local.common_tags, {
    Name = "${var.name}-nat"
  })

  depends_on = [aws_internet_gateway.this]
}

resource "aws_nat_gateway" "this" {
  provider = aws

  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public["${var.envs[0]}-0"].id

  tags = merge(local.common_tags, {
    Name = "${var.name}-nat"
  })
}

resource "aws_route_table" "public" {
  provider = aws
  vpc_id   = aws_vpc.this.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.this.id
  }

  tags = merge(local.common_tags, {
    Name = "${var.name}-public"
  })
}

resource "aws_route_table" "private" {
  provider = aws
  vpc_id   = aws_vpc.this.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.this.id
  }

  tags = merge(local.common_tags, {
    Name = "${var.name}-private"
  })
}

resource "aws_route_table_association" "public" {
  provider = aws
  for_each = aws_subnet.public

  subnet_id      = each.value.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table_association" "private" {
  provider = aws
  for_each = aws_subnet.private

  subnet_id      = each.value.id
  route_table_id = aws_route_table.private.id
}
