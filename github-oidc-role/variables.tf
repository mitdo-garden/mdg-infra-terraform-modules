variable "name" {
  type        = string
  description = "IAM role name"
}

variable "oidc_provider_arn" {
  type        = string
  description = "ARN of the GitHub OIDC provider in the role's account"
}

variable "subject" {
  type        = string
  description = "Allowed GitHub token subject pattern, e.g. repo:owner/repo:*"
}

variable "policy_arn" {
  type        = string
  description = "Managed policy to attach to the role"
  default     = null
}

variable "policy" {
  type        = string
  description = "The role's own IAM policy as JSON"
  default     = null
}
