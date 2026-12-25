variable "name" {
  type        = string
  description = "Queue name"
}

variable "visibility_timeout" {
  type        = number
  description = "Seconds a received message stays hidden. Must be longer than processing takes."
  default     = 30
}

variable "max_receive_count" {
  type        = number
  description = "Attempts before a message moves to the dead-letter queue"
  default     = 5
}
