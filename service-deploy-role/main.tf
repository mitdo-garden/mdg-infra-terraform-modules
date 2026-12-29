# Role the pipeline uses to deploy one service to one env. It can manage only what belongs to that service.
# When a module for a new AWS service is added, allow it here and in task-boundary.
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

locals {
  name    = "mdg-${var.env}-${var.service}"
  account = data.aws_caller_identity.this.account_id
  role    = "arn:aws:iam::${local.account}:role/${local.name}"
  elb     = "arn:aws:elasticloadbalancing:*:${local.account}"
  ec2     = "arn:aws:ec2:*:${local.account}"

  own_tags = { "aws:ResourceTag/Service" = var.service, "aws:ResourceTag/Environment" = var.env }
}

module "role" {
  source = "../github-oidc-role"

  name              = "${local.name}-deploy"
  oidc_provider_arn = data.aws_iam_openid_connect_provider.github.arn
  subject           = "repo:${var.github_owner}@${var.github_owner_id}/${var.service}@*:job_workflow_ref:${var.github_owner}/${var.workflow}"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      # infra/ of the service
      {
        Sid    = "OwnResources"
        Effect = "Allow"
        Action = ["sqs:*", "s3:*"]
        Resource = [
          "arn:aws:sqs:*:${local.account}:${local.name}-*",
          "arn:aws:s3:::${local.name}-*",
        ]
      },

      # Signing keys. A new key's own policy (kms-signing-key) lets this role manage it
      {
        Sid      = "CreateKmsKeys"
        Effect   = "Allow"
        Action   = ["kms:CreateKey", "kms:ListAliases"]
        Resource = "*"
      },
      {
        Sid      = "OwnKmsAliases"
        Effect   = "Allow"
        Action   = ["kms:CreateAlias", "kms:DeleteAlias", "kms:UpdateAlias"]
        Resource = "arn:aws:kms:*:${local.account}:alias/${local.name}-*"
      },

      # Its secrets in Parameter Store (service-secrets)
      {
        Sid    = "OwnSecrets"
        Effect = "Allow"
        Action = [
          "ssm:AddTagsToResource",
          "ssm:DeleteParameter",
          "ssm:GetParameter",
          "ssm:GetParameters",
          "ssm:GetParametersByPath",
          "ssm:ListTagsForResource",
          "ssm:PutParameter",
          "ssm:RemoveTagsFromResource",
        ]
        Resource = [
          "arn:aws:ssm:*:${local.account}:parameter/mdg/${var.service}/${var.env}",
          "arn:aws:ssm:*:${local.account}:parameter/mdg/${var.service}/${var.env}/*",
        ]
      },

      # Where service-secrets copies them from. mdg-infra-core creates this role
      {
        Sid      = "ReadSourceSecrets"
        Effect   = "Allow"
        Action   = "sts:AssumeRole"
        Resource = "arn:aws:iam::${var.secrets_account}:role/${local.name}-secrets-read"
      },

      # The platform creates the task role; the pipeline only changes its permissions
      {
        Sid    = "ReadOwnRoles"
        Effect = "Allow"
        Action = [
          "iam:GetRole",
          "iam:GetRolePolicy",
          "iam:ListAttachedRolePolicies",
          "iam:ListInstanceProfilesForRole",
          "iam:ListRolePolicies",
        ]
        Resource = ["${local.role}-task", "${local.role}-execution"]
      },
      {
        Sid      = "ChangeOwnRolePermissions"
        Effect   = "Allow"
        Action   = ["iam:PutRolePolicy", "iam:DeleteRolePolicy"]
        Resource = ["${local.role}-task", "${local.role}-execution"]
      },
      {
        Sid    = "ManageExecutionRole"
        Effect = "Allow"
        Action = [
          "iam:CreateRole",
          "iam:DeleteRole",
          "iam:TagRole",
          "iam:UntagRole",
        ]
        Resource = "${local.role}-execution"
      },
      {
        Sid       = "AttachExecutionPolicy"
        Effect    = "Allow"
        Action    = ["iam:AttachRolePolicy", "iam:DetachRolePolicy"]
        Resource  = "${local.role}-execution"
        Condition = { ArnEquals = { "iam:PolicyARN" = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy" } }
      },
      {
        Sid       = "GiveRolesToEcs"
        Effect    = "Allow"
        Action    = "iam:PassRole"
        Resource  = ["${local.role}-task", "${local.role}-execution"]
        Condition = { StringEquals = { "iam:PassedToService" = "ecs-tasks.amazonaws.com" } }
      },

      # ECS service and its logs
      {
        Sid    = "OwnEcsService"
        Effect = "Allow"
        Action = [
          "ecs:CreateService",
          "ecs:DeleteService",
          "ecs:DescribeServices",
          "ecs:TagResource",
          "ecs:UntagResource",
          "ecs:UpdateService",
        ]
        Resource = [
          "arn:aws:ecs:*:${local.account}:service/mdg-${var.env}-*-cluster/${var.service}", # its own service, in any cluster of the env,
          "arn:aws:ecs:*:${local.account}:task-definition/${local.name}:*",
        ]
      },
      {
        Sid    = "OwnLogs"
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:DeleteLogGroup",
          "logs:DeleteRetentionPolicy",
          "logs:ListTagsForResource",
          "logs:PutRetentionPolicy",
          "logs:TagResource",
          "logs:UntagResource",
        ]
        Resource = [
          "arn:aws:logs:*:${local.account}:log-group:/mdg/${var.env}/${var.service}",
          "arn:aws:logs:*:${local.account}:log-group:/mdg/${var.env}/${var.service}:*",
        ]
      },

      # Routes from the env's load balancers
      {
        Sid    = "LoadBalancerRoute"
        Effect = "Allow"
        Action = [
          "elasticloadbalancing:AddTags",
          "elasticloadbalancing:CreateRule",
          "elasticloadbalancing:CreateTargetGroup",
          "elasticloadbalancing:DeleteRule",
          "elasticloadbalancing:DeleteTargetGroup",
          "elasticloadbalancing:ModifyRule",
          "elasticloadbalancing:ModifyTargetGroup",
          "elasticloadbalancing:ModifyTargetGroupAttributes",
          "elasticloadbalancing:RemoveTags",
        ]
        Resource = [
          "${local.elb}:targetgroup/${substr(local.name, 0, 25)}-*/*", # same name as in ecs-service
          "${local.elb}:listener/app/mdg-${var.env}/*",
          "${local.elb}:listener-rule/app/mdg-${var.env}/*",
          "${local.elb}:listener/app/mdg-${var.env}-public/*",
          "${local.elb}:listener-rule/app/mdg-${var.env}-public/*",
        ]
      },

      # Security group: created with the service's tags, and changed only with them
      {
        Sid      = "CreateSecurityGroup"
        Effect   = "Allow"
        Action   = "ec2:CreateSecurityGroup"
        Resource = ["${local.ec2}:vpc/*", "${local.ec2}:security-group/*"]
      },
      {
        Sid       = "TagNewSecurityGroup"
        Effect    = "Allow"
        Action    = "ec2:CreateTags"
        Resource  = "${local.ec2}:security-group/*"
        Condition = { StringEquals = { "ec2:CreateAction" = "CreateSecurityGroup" } }
      },
      {
        Sid    = "ChangeOwnSecurityGroup"
        Effect = "Allow"
        Action = [
          "ec2:AuthorizeSecurityGroupEgress",
          "ec2:AuthorizeSecurityGroupIngress",
          "ec2:DeleteSecurityGroup",
          "ec2:RevokeSecurityGroupEgress",
          "ec2:RevokeSecurityGroupIngress",
        ]
        Resource  = "${local.ec2}:security-group/*"
        Condition = { StringEquals = local.own_tags }
      },

      {
        Sid      = "ReadPlatformParameters"
        Effect   = "Allow"
        Action   = ["ssm:GetParameter", "ssm:GetParameters", "ssm:ListTagsForResource"]
        Resource = "arn:aws:ssm:*:${local.account}:parameter/mdg/common/${var.env}/*"
      },
      {
        Sid    = "NoResourceLevelControl" # AWS offers no narrower option for these
        Effect = "Allow"
        Action = [
          "ec2:DescribeNetworkInterfaces",
          "ec2:DescribeSecurityGroupRules",
          "ec2:DescribeSecurityGroups",
          "ec2:DescribeVpcs",
          "ecs:DeregisterTaskDefinition",
          "ecs:DescribeTaskDefinition",
          "ecs:RegisterTaskDefinition",
          "elasticloadbalancing:Describe*",
          "logs:DescribeLogGroups",
          "ssm:DescribeParameters",
        ]
        Resource = "*"
      },
    ]
  })
}
