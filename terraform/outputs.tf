output "app_url" {
  description = "Public application URL (direct ALB URL; access restricted to alb_allowed_cidr)."
  value       = "http://${aws_lb.this.dns_name}"
}

output "alb_dns_name" {
  description = "ALB DNS name (direct entry point)."
  value       = aws_lb.this.dns_name
}

output "target_group_arn" {
  description = "Application target group ARN."
  value       = aws_lb_target_group.app.arn
}

output "asg_name" {
  description = "Auto Scaling group name."
  value       = aws_autoscaling_group.this.name
}

output "db_endpoint" {
  description = "RDS PostgreSQL endpoint (host:port)."
  value       = aws_db_instance.this.endpoint
}

output "db_instance_id" {
  description = "RDS instance identifier."
  value       = aws_db_instance.this.identifier
}

output "db_secret_arn" {
  description = "Secrets Manager ARN holding the RDS-managed master password."
  value       = aws_db_instance.this.master_user_secret[0].secret_arn
  sensitive   = true
}

output "dashboard_url" {
  description = "CloudWatch dashboard URL."
  value       = "https://${var.aws_region}.console.aws.amazon.com/cloudwatch/home?region=${var.aws_region}#dashboards:name=${aws_cloudwatch_dashboard.main.dashboard_name}"
}

output "ssm_start_session_command" {
  description = "Example Session Manager command; replace with an instance ID."
  value       = "aws ssm start-session --target <instance-id>"
}
