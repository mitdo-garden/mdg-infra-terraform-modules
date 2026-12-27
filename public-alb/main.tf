# Public HTTPS load balancer shared by the services of one env.
# Requests are routed by path: each service adds its own rule (public_paths in its service.yaml).
terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
  }
}

data "aws_vpc" "this" {
  id = var.vpc_id
}

# ------------------------------------------------------------------------------
# Certificate. The DNS of the domain is outside AWS, so a person adds the record that proves ownership.
# ------------------------------------------------------------------------------

resource "aws_acm_certificate" "this" {
  domain_name       = var.domain
  validation_method = "DNS"

  lifecycle {
    create_before_destroy = true
  }
}

locals {
  dns_record = one(aws_acm_certificate.this.domain_validation_options)
}

# Shows the record in the log before the wait below
resource "terraform_data" "show_dns_record" {
  triggers_replace = aws_acm_certificate.this.arn

  provisioner "local-exec" {
    command = "echo \"ADD THIS DNS RECORD for ${var.domain}, then keep it: type $TYPE, name $NAME, value $VALUE\""

    environment = {
      TYPE  = local.dns_record.resource_record_type
      NAME  = local.dns_record.resource_record_name
      VALUE = local.dns_record.resource_record_value
    }
  }
}

resource "aws_acm_certificate_validation" "this" {
  certificate_arn = aws_acm_certificate.this.arn

  timeouts {
    create = "45m" # the pipeline's AWS login lasts 60 minutes
  }

  depends_on = [terraform_data.show_dns_record]
}

# ------------------------------------------------------------------------------
# Load balancer
# ------------------------------------------------------------------------------

resource "aws_security_group" "this" {
  name        = "${var.name}-alb"
  description = "HTTPS from the internet"
  vpc_id      = var.vpc_id

  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = [data.aws_vpc.this.cidr_block]
  }

  tags = { Name = "${var.name}-alb" }
}

resource "aws_lb" "this" {
  name                       = var.name
  internal                   = false
  load_balancer_type         = "application"
  subnets                    = var.subnet_ids
  security_groups            = [aws_security_group.this.id]
  drop_invalid_header_fields = true
}

# Each service adds its own rule to this listener (ecs-service module)
resource "aws_lb_listener" "https" {
  load_balancer_arn = aws_lb.this.arn
  port              = 443
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-Res-PQ-2025-09"
  certificate_arn   = aws_acm_certificate_validation.this.certificate_arn

  default_action {
    type = "fixed-response"

    fixed_response {
      content_type = "text/plain"
      message_body = "Path is not configured"
      status_code  = "503"
    }
  }
}

# ------------------------------------------------------------------------------
# Stable name. Always points to the current load balancer, so the CNAME of the domain never changes.
# ------------------------------------------------------------------------------

data "aws_route53_zone" "this" {
  name = regex("^[^.]+[.](.+)$", var.alias_name)[0] # everything after the first dot
}

resource "aws_route53_record" "this" {
  zone_id = data.aws_route53_zone.this.zone_id
  name    = var.alias_name
  type    = "A"

  alias {
    name                   = aws_lb.this.dns_name
    zone_id                = aws_lb.this.zone_id
    evaluate_target_health = false
  }
}
