output "listener_arn" {
  value = aws_lb_listener.http.arn
}

output "security_group_id" {
  value = aws_security_group.this.id
}

output "domain" {
  value = aws_route53_zone.this.name
}
