variable "name" {
  type        = string
  description = "Role name: mdg-<env>-<service>-task (ecs-service looks it up by this name)"
}

variable "permissions_boundary" {
  type        = string
  description = "ARN of a policy that limits what the role can ever do"
  default     = null
}
