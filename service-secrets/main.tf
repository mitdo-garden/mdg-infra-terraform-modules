# Creates the secrets of one service in Parameter Store, without their values.
# The apply then waits until someone has pasted every value in AWS, so the app never starts without them.
# Raising the number of a secret makes the next apply wait for a new value.
# Values never enter Terraform, its state, or GitHub.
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

resource "aws_ssm_parameter" "this" {
  for_each = var.secrets

  name             = "${local.path}/${each.key}"
  type             = "SecureString"
  value_wo         = "not-set"
  value_wo_version = 1
  overwrite        = true # takes over a parameter made by hand; its old value stays in the parameter's history

  lifecycle {
    ignore_changes = all # an update from here would put the placeholder back
  }
}

# The parameter's version when a value was asked for. Any later version is the pasted value.
# While the number is still 1, a parameter that already has a value is not asked for again.
resource "terraform_data" "asked_at" {
  for_each = var.secrets

  input            = aws_ssm_parameter.this[each.key].version
  triggers_replace = each.value

  lifecycle {
    ignore_changes = [input] # keep it until the number is raised again
  }
}

resource "terraform_data" "wait" {
  triggers_replace = var.secrets

  provisioner "local-exec" {
    interpreter = ["bash"]
    command     = "${path.module}/wait.sh"

    environment = {
      SECRETS_PATH = local.path
      SECRETS      = join(" ", [for name in sort(keys(var.secrets)) : "${name}:${terraform_data.asked_at[name].output}:${var.secrets[name]}"])
      WAIT_MINUTES = var.wait_minutes
    }
  }
}
