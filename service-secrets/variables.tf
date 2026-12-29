variable "name" {
  type        = string
  description = "mdg-<env>-<service>, the \"name\" variable of the service's .infra folder"
}

variable "secrets" {
  type        = map(number)
  description = "Secret names, the same as under \"secrets\" in service.yaml, each with a number. Raise it to copy the value again."

  validation {
    condition     = length(var.secrets) > 0 && alltrue([for s in keys(var.secrets) : can(regex("^[A-Za-z_][A-Za-z0-9_]*$", s))])
    error_message = "Give at least one name, made of letters, digits and underscores."
  }
}

variable "source_account" {
  type        = string
  description = "ID of the AWS account where the values are kept"

  validation {
    condition     = can(regex("^[0-9]{12}$", var.source_account))
    error_message = "source_account must be an AWS account ID of 12 digits, in quotes."
  }
}

variable "source_region" {
  type        = string
  description = "Region where the values are kept"
  default     = "eu-central-1"
}

variable "wait_minutes" {
  type        = number
  description = "How long the apply waits for the values of new secrets. The pipeline's AWS login lasts 60 minutes, so stay well below."
  default     = 30

  validation {
    condition     = var.wait_minutes >= 1 && var.wait_minutes <= 40 && floor(var.wait_minutes) == var.wait_minutes
    error_message = "wait_minutes must be a whole number from 1 to 40."
  }
}
