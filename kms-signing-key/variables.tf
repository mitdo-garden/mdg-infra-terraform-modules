variable "name" {
  type        = string
  description = "Key alias without \"alias/\": mdg-<env>-<service>-<purpose>"
}

variable "signer_role" {
  type        = string
  description = "Name of the existing role that signs: mdg-<env>-<service>-task"
}

variable "admin_role" {
  type        = string
  description = "Name of the existing role that manages the key, but cannot sign: mdg-<env>-<service>-deploy"
}
