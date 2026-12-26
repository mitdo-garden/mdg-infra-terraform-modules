output "listener_arn" {
  value = aws_lb_listener.https.arn
}

output "security_group_id" {
  value = aws_security_group.this.id
}

output "dns_name" {
  description = "The domain's CNAME record must point here"
  value       = aws_lb.this.dns_name
}
