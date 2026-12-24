variable "name" {
  type        = string
  description = "Name prefix for the VPC resources, e.g. mdg"
}

variable "cidr" {
  type        = string
  description = "VPC CIDR block (a /16; the last /24 is used for the NAT gateway)"
}
