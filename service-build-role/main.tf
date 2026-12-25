# Role the pipeline uses in the shared account, for one service: push its images, keep its Terraform state.
# The repo must put "repository" and "job_workflow_ref" in its OIDC subject.
# GitHub then sends repo:<owner>@<owner id>/<repo>@<repo id>:job_workflow_ref:<workflow>.
terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
  }
}

data "aws_caller_identity" "this" {}

data "aws_iam_openid_connect_provider" "github" {
  url = "https://token.actions.githubusercontent.com"
}

module "role" {
  source = "../github-oidc-role"

  name              = "mdg-${var.service}-build"
  oidc_provider_arn = data.aws_iam_openid_connect_provider.github.arn
  subject           = "repo:${var.github_owner}@${var.github_owner_id}/${var.service}@*:job_workflow_ref:${var.github_owner}/${var.workflow}"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "LogInToEcr"
        Effect   = "Allow"
        Action   = "ecr:GetAuthorizationToken"
        Resource = "*"
      },
      {
        Sid    = "PushOwnImages"
        Effect = "Allow"
        Action = [
          "ecr:BatchCheckLayerAvailability",
          "ecr:BatchGetImage",
          "ecr:CompleteLayerUpload",
          "ecr:DescribeImages",
          "ecr:GetDownloadUrlForLayer",
          "ecr:InitiateLayerUpload",
          "ecr:PutImage",
          "ecr:UploadLayerPart",
        ]
        Resource = "arn:aws:ecr:*:${data.aws_caller_identity.this.account_id}:repository/mdg/${var.service}"
      },
      {
        Sid       = "ListOwnState"
        Effect    = "Allow"
        Action    = "s3:ListBucket"
        Resource  = "arn:aws:s3:::${var.state_bucket}"
        Condition = { StringLike = { "s3:prefix" = "services/${var.service}/*" } }
      },
      {
        Sid      = "OwnState"
        Effect   = "Allow"
        Action   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
        Resource = "arn:aws:s3:::${var.state_bucket}/services/${var.service}/*"
      },
    ]
  })
}
