variable "name" {
  type        = string
  description = "Load balancer name, e.g. mdg-dev"
}

variable "vpc_id" {
  type = string
}

variable "subnet_ids" {
  type        = list(string)
  description = "Private subnets, in at least two zones"
}

variable "domain" {
  type        = string
  description = "Private domain for the services, e.g. dev.mdg.internal"
}
