# Fills in the secret of one service: mdg/<service>/<env> in Secrets Manager of the shared account, one JSON object with
# all its values. mdg-infra-core creates the secret itself. ECS reads it there directly, so there are no copies.
# New names are added with a placeholder. The apply then waits until someone has entered the values.
# Values never enter Terraform's plan or state, or GitHub.
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.80"
    }
  }
}

locals {
  parts = regex("^mdg-(dev|prd)-(.+)$", var.name)

  # mdg-infra-core creates this role. Only the deploy role of the same service and env may use it.
  source_role = "arn:aws:iam::${var.source_account}:role/${var.name}-secrets-read"
}

provider "aws" {
  alias  = "source"
  region = var.source_region

  assume_role {
    role_arn     = local.source_role
    session_name = "service-secrets"
  }
}

# Only its ARN, not its values
data "aws_secretsmanager_secret" "this" {
  provider = aws.source

  name = "mdg/${local.parts[1]}/${local.parts[0]}"
}

resource "terraform_data" "values" {
  triggers_replace = [data.aws_secretsmanager_secret.this.arn, sort(tolist(var.secrets))]

  provisioner "local-exec" {
    interpreter = ["bash"]
    command     = "${path.module}/fill.sh"

    environment = {
      ROLE_ARN      = local.source_role
      SOURCE_REGION = var.source_region
      SECRET_NAME   = data.aws_secretsmanager_secret.this.name
      SECRETS       = join(" ", sort(tolist(var.secrets)))
      WAIT_MINUTES  = var.wait_minutes
    }
  }
}

# Up to v0.20.0 the values were copied to Parameter Store of the service's account. Terraform only forgets those copies,
# so that going back stays possible. Delete them by hand once every env runs without them.
removed {
  from = aws_ssm_parameter.this

  lifecycle {
    destroy = false
  }
}
