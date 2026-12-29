output "arn" {
  value       = data.aws_secretsmanager_secret.this.arn
  description = "Give it to ECS with: output \"secrets_arn\""
}
