variable "service" {
  type        = string
  description = "Service name, e.g. order-service"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,39}$", var.service)) && var.service != "common"
    error_message = "service must be 2-40 lowercase letters, digits or hyphens, start with a letter, and not be \"common\"."
  }
}

variable "env" {
  type        = string
  description = "dev or prd"

  validation {
    condition     = contains(["dev", "prd"], var.env)
    error_message = "env must be dev or prd."
  }
}

variable "cluster" {
  type        = string
  description = "Short name of the cluster: mdg-<env>-<cluster>-cluster. Must be listed in clusters.yaml of mdg-infra-core."
  default     = "mitdo"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]*$", var.cluster))
    error_message = "cluster must be a short name such as mitdo."
  }
}

variable "image" {
  type        = string
  description = "Full image address with its version tag"
}

variable "port" {
  type        = number
  description = "Port the app listens on. Leave out for a worker."
  default     = null
}

variable "health_check" {
  type        = string
  description = "Path that returns 200 when the app is healthy. Used only with public_paths."
  default     = "/health"
}

variable "public_paths" {
  type        = list(string)
  description = "Paths open to the internet, e.g. [\"/auth*\"]. Used only with a port; the env needs a public load balancer."
  default     = []

  validation {
    condition     = length(var.public_paths) <= 5 && alltrue([for p in var.public_paths : can(regex("^/[A-Za-z0-9]", p))])
    error_message = "public_paths takes at most 5 paths. Each starts with / and a letter or digit, e.g. /auth*."
  }
}

variable "container_health_check" {
  type        = string
  description = "Command run inside the container every 30 seconds; it must exit 0 when the app is healthy. ECS replaces the task after 3 failures."
  default     = null
}

variable "cpu" {
  type        = number
  description = "CPU units, 1024 = 1 vCPU. Fargate accepts only certain cpu and memory pairs."
  default     = 256
}

variable "memory" {
  type        = number
  description = "Memory in MB"
  default     = 512
}

variable "replicas" {
  type        = number
  description = "Number of tasks to keep running"
  default     = 1
}

variable "environment" {
  type        = map(string)
  description = "Environment variables for the app"
  default     = {}
}

variable "secrets" {
  type        = list(string)
  description = "Secret names. Each becomes an environment variable of the app"
  default     = []
}

variable "secrets_arn" {
  type        = string
  description = "The secret in Secrets Manager with the values, also in another account. Null reads /mdg/<service>/<env>/<name> in Parameter Store"
  default     = null
}

variable "log_retention_days" {
  type    = number
  default = 30
}
