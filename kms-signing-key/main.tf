# Asymmetric KMS key (P-256) that signs, e.g. ES256 JWTs. Only signer_role can sign with it.
terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
  }
}

data "aws_caller_identity" "this" {}

locals {
  account = data.aws_caller_identity.this.account_id
  role    = "arn:aws:iam::${local.account}:role"
}

resource "aws_kms_key" "this" {
  description              = var.name
  key_usage                = "SIGN_VERIFY"
  customer_master_key_spec = "ECC_NIST_P256"
  deletion_window_in_days  = 30

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        # dev and prd share an account, so IAM policies of service roles must not open this key
        Sid       = "AccountAdminsButNotServiceRoles"
        Effect    = "Allow"
        Principal = { AWS = "arn:aws:iam::${local.account}:root" }
        Action    = "kms:*"
        Resource  = "*"
        Condition = { ArnNotLike = { "aws:PrincipalArn" = ["${local.role}/mdg-*-deploy", "${local.role}/mdg-*-task"] } }
      },
      {
        Sid       = "PipelineManages"
        Effect    = "Allow"
        Principal = { AWS = "${local.role}/${var.admin_role}" }
        Action = [
          "kms:CreateAlias",
          "kms:DeleteAlias",
          "kms:DescribeKey",
          "kms:EnableKey",
          "kms:GetKeyPolicy",
          "kms:GetKeyRotationStatus",
          "kms:ListResourceTags",
          "kms:PutKeyPolicy",
          "kms:ScheduleKeyDeletion",
          "kms:TagResource",
          "kms:UntagResource",
          "kms:UpdateAlias",
          "kms:UpdateKeyDescription",
        ]
        Resource = "*"
      },
      {
        Sid       = "ServiceSigns"
        Effect    = "Allow"
        Principal = { AWS = "${local.role}/${var.signer_role}" }
        Action    = ["kms:Sign", "kms:GetPublicKey"]
        Resource  = "*"
      },
    ]
  })
}

resource "aws_kms_alias" "this" {
  name          = "alias/${var.name}"
  target_key_id = aws_kms_key.this.key_id
}
