variable "parameters" {
  type = map(object({
    value = string
    type  = optional(string, "String")
  }))
  description = "SSM parameters keyed by full parameter name"
}
