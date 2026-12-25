# Adds a service's own permissions to its existing task role.
terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
  }
}

resource "aws_iam_role_policy" "this" {
  name   = "service-permissions"
  role   = var.role
  policy = var.policy
}
