output "listener_arn" {
  value = aws_lb_listener.https.arn
}

output "security_group_id" {
  value = aws_security_group.this.id
}

output "dns_name" {
  description = "AWS name of the load balancer. It changes when the load balancer is recreated: use alias_name for DNS."
  value       = aws_lb.this.dns_name
}
