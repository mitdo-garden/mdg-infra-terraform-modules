output "revision" {
  value       = substr(md5(jsonencode(var.secrets)), 0, 8)
  description = "Changes with any number. As an environment variable it makes ECS restart the app with the new values."
}
