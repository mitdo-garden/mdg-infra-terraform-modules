variable "name" {
  type        = string
  description = "mdg-<env>-<service>, the \"name\" variable of the service's .infra folder"
}

variable "secrets" {
  type        = map(number)
  description = "Secret names, the same as under \"secrets\" in service.yaml, each with a number. Raise it to be asked for a new value."

  validation {
    condition     = length(var.secrets) > 0 && alltrue([for s in keys(var.secrets) : can(regex("^[A-Za-z_][A-Za-z0-9_]*$", s))])
    error_message = "Give at least one name, made of letters, digits and underscores."
  }
}

variable "wait_minutes" {
  type        = number
  description = "How long the apply waits for the values. The pipeline's AWS login lasts 60 minutes, so stay well below."
  default     = 30

  validation {
    condition     = var.wait_minutes >= 1 && var.wait_minutes <= 40 && floor(var.wait_minutes) == var.wait_minutes
    error_message = "wait_minutes must be a whole number from 1 to 40."
  }
}
