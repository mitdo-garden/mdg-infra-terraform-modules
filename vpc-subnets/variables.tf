variable "vpc_name" {
  type        = string
  description = "name given to the vpc module"
}

variable "env" {
  type = string
}

variable "public_netnums" {
  type        = list(number)
  description = "Third octet of each public /24, one per availability zone. Must not overlap another env."
}

variable "private_netnums" {
  type        = list(number)
  description = "Third octet of each private /24, one per availability zone. Must not overlap another env."
}
