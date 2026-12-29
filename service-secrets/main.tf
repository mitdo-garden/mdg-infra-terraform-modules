# Copies the secrets of one service from the account where they are kept to the service's own account.
# New secrets are first created there without a value. The apply then waits until someone has entered it.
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

  # mdg-infra-core creates this role. Only the deploy role of the same service and env may use it.
  source_role = "arn:aws:iam::${var.source_account}:role/${var.name}-secrets-read"
  placeholder = "not-set" # Parameter Store has no empty values
}

provider "aws" {
  alias  = "source"
  region = var.source_region

  assume_role {
    role_arn     = local.source_role
    session_name = "copy-secrets"
  }
}

# A script and not a resource: Terraform must never change or delete the originals
resource "terraform_data" "source" {
  input            = "arn:aws:ssm:${var.source_region}:${var.source_account}:parameter${local.path}"
  triggers_replace = [var.source_account, var.source_region, sort(keys(var.secrets))]

  provisioner "local-exec" {
    interpreter = ["bash"]
    command     = "${path.module}/create.sh"

    environment = {
      ROLE_ARN      = local.source_role
      SOURCE_REGION = var.source_region
      SECRETS_PATH  = local.path
      SECRETS       = join(" ", sort(keys(var.secrets)))
      PLACEHOLDER   = local.placeholder
      WAIT_MINUTES  = var.wait_minutes
    }
  }
}

# Read during the plan. When there are new secrets to create, "output" is only known after that, so this waits for the apply.
ephemeral "aws_ssm_parameter" "source" {
  for_each = var.secrets
  provider = aws.source

  arn = "${terraform_data.source.output}/${each.key}"

  lifecycle {
    postcondition {
      condition     = self.value != local.placeholder
      error_message = "${each.key} has no value yet. Edit ${local.path}/${each.key} in Parameter Store of account ${var.source_account}, ${var.source_region}, then run the deploy again."
    }
  }
}

resource "aws_ssm_parameter" "this" {
  for_each = var.secrets

  name             = "${local.path}/${each.key}"
  type             = "SecureString"
  value_wo         = ephemeral.aws_ssm_parameter.source[each.key].value
  value_wo_version = each.value
  overwrite        = true # takes over a parameter made by hand; its old value stays in the parameter's history
}
