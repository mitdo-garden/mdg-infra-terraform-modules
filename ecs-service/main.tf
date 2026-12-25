# One Fargate service: task definition, ECS service, logs, security group and execution role.
# The task role mdg-<env>-<service>-task must already exist (task-role module).
terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
  }
}

data "aws_region" "this" {}

data "aws_caller_identity" "this" {}

# Published by mdg-infra-core
data "aws_ssm_parameter" "common" {
  for_each = toset(["vpc/vpc_id", "vpc/cidr", "vpc/private_subnet_ids", "ecs/cluster_arn"])

  name = "/mdg/common/${var.env}/${each.value}"
}

data "aws_iam_role" "task" {
  name = "${local.name}-task"
}

locals {
  name   = "mdg-${var.env}-${var.service}"
  common = { for k, p in data.aws_ssm_parameter.common : k => p.insecure_value }

  secrets_path = "arn:aws:ssm:${data.aws_region.this.name}:${data.aws_caller_identity.this.account_id}:parameter/mdg/${var.service}/${var.env}"
}

# ------------------------------------------------------------------------------
# Execution role: used by ECS to pull the image, write logs and read secrets
# ------------------------------------------------------------------------------

resource "aws_iam_role" "execution" {
  name = "${local.name}-execution"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ecs-tasks.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy_attachment" "execution" {
  role       = aws_iam_role.execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

resource "aws_iam_role_policy" "secrets" {
  count = length(var.secrets) > 0 ? 1 : 0

  name = "read-secrets"
  role = aws_iam_role.execution.name
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = "ssm:GetParameters"
      Resource = [for s in var.secrets : "${local.secrets_path}/${s}"]
    }]
  })
}

# ------------------------------------------------------------------------------
# Service
# ------------------------------------------------------------------------------

resource "aws_cloudwatch_log_group" "this" {
  name              = "/mdg/${var.env}/${var.service}"
  retention_in_days = var.log_retention_days
}

resource "aws_security_group" "this" {
  name        = local.name
  description = "ECS service ${local.name}"
  vpc_id      = local.common["vpc/vpc_id"]

  dynamic "ingress" {
    for_each = var.port == null ? [] : [var.port]

    content {
      description = "App port, from inside the VPC"
      from_port   = ingress.value
      to_port     = ingress.value
      protocol    = "tcp"
      cidr_blocks = [local.common["vpc/cidr"]]
    }
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = local.name }
}

resource "aws_ecs_task_definition" "this" {
  family                   = local.name
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = var.cpu
  memory                   = var.memory
  execution_role_arn       = aws_iam_role.execution.arn
  task_role_arn            = data.aws_iam_role.task.arn

  container_definitions = jsonencode([{
    name         = var.service
    image        = var.image
    essential    = true
    portMappings = var.port == null ? [] : [{ containerPort = var.port, hostPort = var.port, protocol = "tcp" }]
    environment  = [for k, v in var.environment : { name = k, value = v }]
    secrets      = [for s in var.secrets : { name = s, valueFrom = "${local.secrets_path}/${s}" }]

    logConfiguration = {
      logDriver = "awslogs"
      options = {
        "awslogs-group"         = aws_cloudwatch_log_group.this.name
        "awslogs-region"        = data.aws_region.this.name
        "awslogs-stream-prefix" = "app"
      }
    }
  }])
}

resource "aws_ecs_service" "this" {
  name            = var.service
  cluster         = local.common["ecs/cluster_arn"]
  task_definition = aws_ecs_task_definition.this.arn
  desired_count   = var.replicas

  # prd always runs on demand; other envs use Spot, which can be interrupted
  capacity_provider_strategy {
    capacity_provider = var.env == "prd" ? "FARGATE" : "FARGATE_SPOT"
    weight            = 1
  }

  network_configuration {
    subnets         = split(",", local.common["vpc/private_subnet_ids"])
    security_groups = [aws_security_group.this.id]
  }

  # a deploy that cannot start goes back to the previous version
  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  depends_on = [
    aws_iam_role_policy_attachment.execution,
    aws_iam_role_policy.secrets,
  ]
}
