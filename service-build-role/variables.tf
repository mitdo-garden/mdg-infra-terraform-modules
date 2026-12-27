variable "service" {
  type        = string
  description = "Service name, same as its repo name"
}

variable "github_owner" {
  type    = string
  default = "mitdo-garden"
}

variable "github_owner_id" {
  type        = string
  description = "Numeric ID of the GitHub organization"
  default     = "346902641"
}

variable "workflow" {
  type        = string
  description = "The only workflow that may use the role, and its version"
  default     = "mdg-github-workflow-central/.github/workflows/deploy-ecs-service.yml@refs/tags/v1"
}

variable "state_bucket" {
  type        = string
  description = "Terraform state bucket"
}
