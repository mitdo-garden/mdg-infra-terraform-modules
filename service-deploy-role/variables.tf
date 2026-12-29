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

variable "env" {
  type        = string
  description = "dev or prd"
}

variable "secrets_account" {
  type        = string
  description = "ID of the AWS account where the values of the service secrets are kept"
  default     = "515048575106"
}
