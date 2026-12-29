# Copies the secrets of one service from the account where they are kept to the service's own account.
# ECS reads only the copies, so running services do not depend on the other account.
# Raising the number of a secret copies its value again.
# Values never enter Terraform's plan or state, or GitHub.
terraform {
  required_version = ">= 1.11.0" # write-only values

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.100"
    }
  }
}

locals {
  # mdg-<env>-<service> becomes /mdg/<service>/<env>, where ecs-service looks
  parts = regex("^mdg-(dev|prd)-(.+)$", var.name)
  path  = "/mdg/${local.parts[1]}/${local.parts[0]}"
}

# mdg-infra-core creates this role. Only the deploy role of the same service and env may use it.
provider "aws" {
  alias  = "source"
  region = var.source_region

  assume_role {
    role_arn     = "arn:aws:iam::${var.source_account}:role/${var.name}-secrets-read"
    session_name = "copy-secrets"
  }
}

# Read on every plan, so a missing value stops the pipeline before anything changes
ephemeral "aws_ssm_parameter" "source" {
  for_each = var.secrets
  provider = aws.source

  arn = "arn:aws:ssm:${var.source_region}:${var.source_account}:parameter${local.path}/${each.key}"
}

resource "aws_ssm_parameter" "this" {
  for_each = var.secrets

  name             = "${local.path}/${each.key}"
  type             = "SecureString"
  value_wo         = ephemeral.aws_ssm_parameter.source[each.key].value
  value_wo_version = each.value
  overwrite        = true # takes over a parameter made by hand; its old value stays in the parameter's history
}
