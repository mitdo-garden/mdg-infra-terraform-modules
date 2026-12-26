# One Fargate service: task definition, ECS service, logs, security group and execution role.
# With a port it is also reachable at http://<service>.<env domain> through the env's load balancer.
# With public_paths, those paths are also served on the internet by the env's public load balancer.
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
  for_each = toset(concat(
    ["vpc/vpc_id", "vpc/private_subnet_ids", local.cluster],
    local.http ? ["alb/listener_arn", "alb/security_group_id"] : [],
    local.public ? ["public_alb/listener_arn", "public_alb/security_group_id"] : [],
  ))

  name = "/mdg/common/${var.env}/${each.value}"
}

data "aws_iam_role" "task" {
  name = "${local.name}-task"
}

locals {
  name = "mdg-${var.env}-${var.service}"
  http = var.port != null

  public = local.http && length(var.public_paths) > 0

  cluster = "ecs/clusters/${var.cluster}"
  common  = { for k, p in data.aws_ssm_parameter.common : k => p.insecure_value }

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
    for_each = local.http ? [var.port] : []

    content {
      description = "App port, from the load balancer"
      from_port   = ingress.value
      to_port     = ingress.value
      protocol    = "tcp"
      security_groups = concat(
        [local.common["alb/security_group_id"]],
        local.public ? [local.common["public_alb/security_group_id"]] : [],
      )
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

resource "aws_lb_target_group" "this" {
  count = local.http ? 1 : 0

  # names are limited to 32 characters, so long ones are cut and made unique
  name        = "${substr(local.name, 0, 25)}-${substr(md5(local.name), 0, 6)}"
  vpc_id      = local.common["vpc/vpc_id"]
  target_type = "ip"
  protocol    = "HTTP"
  port        = 80 # placeholder: ECS registers each task with the app's port

  deregistration_delay = 30

  health_check {
    path = var.health_check
  }
}

resource "aws_lb_listener_rule" "this" {
  count = local.http ? 1 : 0

  listener_arn = local.common["alb/listener_arn"]

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.this[0].arn
  }

  condition {
    host_header {
      values = ["${var.service}.*"]
    }
  }
}

# A target group works with one load balancer only, so the public one needs its own
resource "aws_lb_target_group" "public" {
  count = local.public ? 1 : 0

  name        = "${substr(local.name, 0, 25)}-${substr(md5("${local.name}-public"), 0, 6)}"
  vpc_id      = local.common["vpc/vpc_id"]
  target_type = "ip"
  protocol    = "HTTP"
  port        = 80 # placeholder: ECS registers each task with the app's port

  deregistration_delay = 30

  health_check {
    path = var.health_check
  }
}

resource "aws_lb_listener_rule" "public" {
  count = local.public ? 1 : 0

  listener_arn = local.common["public_alb/listener_arn"]

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.public[0].arn
  }

  condition {
    path_pattern {
      values = var.public_paths
    }
  }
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

    healthCheck = var.container_health_check == null ? null : {
      command     = ["CMD-SHELL", var.container_health_check]
      interval    = 30
      timeout     = 5
      retries     = 3
      startPeriod = 60 # failures while the app starts do not count
    }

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
  cluster         = local.common[local.cluster]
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

  dynamic "load_balancer" {
    for_each = concat(aws_lb_target_group.this, aws_lb_target_group.public)

    content {
      target_group_arn = load_balancer.value.arn
      container_name   = var.service
      container_port   = var.port
    }
  }

  # time for the app to start before failed health checks count
  health_check_grace_period_seconds = local.http ? 60 : null

  # a deploy that cannot start goes back to the previous version
  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  depends_on = [
    aws_iam_role_policy_attachment.execution,
    aws_iam_role_policy.secrets,
    aws_lb_listener_rule.this, # the target group must be in use by the load balancer first
    aws_lb_listener_rule.public,
  ]
}
