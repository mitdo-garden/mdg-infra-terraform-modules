variable "role" {
  type        = string
  description = "Name of the existing task role"
}

variable "policy" {
  type        = string
  description = "IAM policy as JSON, e.g. from jsonencode"
}
