variable "name" {
  type        = string
  description = "Name prefix, e.g. mdg"
}

variable "vpc_id" {
  type = string
}

variable "endpoints" {
  description = "Endpoints to create, keyed by a short name"

  type = map(object({
    type         = string                 # Gateway, Interface or GatewayLoadBalancer
    service      = optional(string)       # AWS service, e.g. s3, ssm, ecr.api
    service_name = optional(string)       # or a full name, e.g. com.amazonaws.vpce.<region>.vpce-svc-...
    subnet_ids   = optional(list(string)) # overrides var.subnet_ids
    private_dns  = optional(bool)         # Interface only
    region       = optional(string)       # the service's region, if not the VPC's (Interface only)
  }))

  default = {
    s3 = { type = "Gateway", service = "s3" }
  }

  validation {
    condition     = alltrue([for e in var.endpoints : contains(["Gateway", "Interface", "GatewayLoadBalancer"], e.type)])
    error_message = "type must be Gateway, Interface or GatewayLoadBalancer."
  }

  validation {
    condition     = alltrue([for e in var.endpoints : (e.service == null) != (e.service_name == null)])
    error_message = "Set exactly one of service or service_name for each endpoint."
  }
}

variable "route_table_ids" {
  type        = list(string)
  description = "Route tables that get a route to the Gateway endpoints"
  default     = []
}

variable "subnet_ids" {
  type        = list(string)
  description = "Default subnets for Interface and GatewayLoadBalancer endpoints, at most one per availability zone"
  default     = []
}

variable "interface_ports" {
  type        = list(number)
  description = "TCP ports the VPC may reach on the Interface endpoints"
  default     = [443]
}
