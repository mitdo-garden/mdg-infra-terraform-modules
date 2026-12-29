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
