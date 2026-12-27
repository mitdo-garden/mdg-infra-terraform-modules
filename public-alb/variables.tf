variable "name" {
  type        = string
  description = "Load balancer name: mdg-<env>-public. The deploy roles only accept this name."

  validation {
    condition     = can(regex("^mdg-(dev|prd)-public$", var.name))
    error_message = "name must be mdg-dev-public or mdg-prd-public."
  }
}

variable "vpc_id" {
  type = string
}

variable "subnet_ids" {
  type        = list(string)
  description = "Public subnets, one in every zone where the services run. A service in any other zone gets no requests."
}

variable "domain" {
  type        = string
  description = "Public host name, e.g. api.mitdo.cloud"
}

variable "alias_name" {
  type        = string
  description = "Stable name of the load balancer, e.g. api.aws.mitdo.cloud. Its Route 53 zone (aws.mitdo.cloud) must exist in the same account."
}
