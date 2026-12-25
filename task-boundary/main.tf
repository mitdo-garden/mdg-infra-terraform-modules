# The most any task role of one env can do, whatever its own policy says.
# It grants nothing itself. Add new AWS services here when a module for them is added.
terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
  }
}

data "aws_caller_identity" "this" {}

locals {
  prefix  = "mdg-${var.env}-"
  account = data.aws_caller_identity.this.account_id
}

resource "aws_iam_policy" "this" {
  name        = "mdg-${var.env}-task-boundary"
  description = "Limit for the task roles of ${var.env}"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "S3"
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject",
          "s3:ListBucket",
          "s3:AbortMultipartUpload",
          "s3:ListMultipartUploadParts",
        ]
        Resource = ["arn:aws:s3:::${local.prefix}*"]
      },
      {
        Sid    = "SQS"
        Effect = "Allow"
        Action = [
          "sqs:SendMessage",
          "sqs:ReceiveMessage",
          "sqs:DeleteMessage",
          "sqs:ChangeMessageVisibility",
          "sqs:GetQueueAttributes",
          "sqs:GetQueueUrl",
        ]
        Resource = ["arn:aws:sqs:*:${local.account}:${local.prefix}*"]
      },
      {
        Sid      = "KMS" # key ARNs have no names; the policy of each key (kms-signing-key) lets in only its own service
        Effect   = "Allow"
        Action   = ["kms:Sign", "kms:GetPublicKey"]
        Resource = ["arn:aws:kms:*:${local.account}:key/*"]
      },
    ]
  })
}
