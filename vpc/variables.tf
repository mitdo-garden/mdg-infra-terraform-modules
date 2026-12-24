variable "name" {
  type        = string
  description = "Name prefix for shared VPC resources, e.g. mdg"
}

variable "envs" {
  type        = list(string)
  description = "Envs that get their own public and private subnets inside this VPC. Order controls CIDR offsets."
  default     = ["dev", "prd"]
}

variable "cidr" {
  type        = string
  description = "VPC CIDR block"
}

variable "az_count" {
  type        = number
  description = "Number of availability zones to spread each env's subnets across"
  default     = 2
}
