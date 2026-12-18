output "alerts_topic_arn" {
  description = "SNS topic ARN for CloudWatch alarms."
  value       = aws_sns_topic.alerts.arn
}

output "dashboard_names" {
  description = "CloudWatch dashboard names."
  value = {
    for k, d in aws_cloudwatch_dashboard.this : k => d.dashboard_name
  }
}

output "log_group_names" {
  description = "CloudWatch log group names for VPC Flow Logs and ECS events."
  value = {
    for k, lg in aws_cloudwatch_log_group.this : k => lg.name
  }
}

output "alarm_names" {
  description = "CloudWatch alarm names."
  value = {
    for k, a in aws_cloudwatch_metric_alarm.this : k => a.alarm_name
  }
}
