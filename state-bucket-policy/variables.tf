variable "bucket_name" {
  type        = string
  description = "Name of the existing Terraform state bucket"
}

variable "account_ids" {
  type        = list(string)
  description = "AWS account IDs allowed to read and write state"
}
