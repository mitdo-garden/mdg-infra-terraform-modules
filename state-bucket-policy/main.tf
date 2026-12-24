data "aws_s3_bucket" "tf_state" {
  bucket = var.bucket_name
}

resource "aws_s3_bucket_policy" "tf_state_cross_account" {
  bucket = data.aws_s3_bucket.tf_state.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowCrossAccountTerraformState"
        Effect = "Allow"
        Principal = {
          AWS = [for id in var.account_ids : "arn:aws:iam::${id}:root"]
        }
        Action = [
          "s3:ListBucket",
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject"
        ]
        Resource = [
          data.aws_s3_bucket.tf_state.arn,
          "${data.aws_s3_bucket.tf_state.arn}/*"
        ]
      }
    ]
  })
}
