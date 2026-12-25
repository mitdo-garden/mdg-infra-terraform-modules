variable "name" {
  type        = string
  description = "Cluster name, e.g. mdg-dev-mitdo-cluster"
}

variable "container_insights" {
  type        = bool
  description = "Send detailed metrics to CloudWatch (billed)"
  default     = false
}

variable "default_capacity_provider" {
  type        = string
  description = "FARGATE, or FARGATE_SPOT (cheaper, but tasks can be interrupted)"
  default     = "FARGATE"

  validation {
    condition     = contains(["FARGATE", "FARGATE_SPOT"], var.default_capacity_provider)
    error_message = "default_capacity_provider must be FARGATE or FARGATE_SPOT."
  }
}
