output "bucket_name" {
  value      = data.aws_s3_bucket.tf_state.bucket
  depends_on = [aws_s3_bucket_policy.tf_state_cross_account]
}
