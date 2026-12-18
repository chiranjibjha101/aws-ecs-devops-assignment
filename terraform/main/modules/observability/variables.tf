variable "context" {
  description = "cloudposse/label/null context object."
  type        = any
}

variable "aws_region" {
  description = "AWS region for dashboard widgets."
  type        = string
}

variable "vpc_id" {
  description = "VPC ID for VPC Flow Logs."
  type        = string
}

variable "alb_arn_suffix" {
  description = "ALB ARN suffix for CloudWatch metrics."
  type        = string
}

variable "target_group_arn_suffix" {
  description = "Target group ARN suffix for CloudWatch metrics."
  type        = string
}

variable "ecs_cluster_name" {
  description = "ECS cluster name."
  type        = string
}

variable "ecs_cluster_arn" {
  description = "ECS cluster ARN for EventBridge filtering."
  type        = string
}

variable "ecs_service_name" {
  description = "ECS service name."
  type        = string
}

variable "ecs_log_group_name" {
  description = "CloudWatch log group name for application container logs."
  type        = string
}

variable "db_instance_id" {
  description = "RDS instance identifier."
  type        = string
}

variable "log_retention_days" {
  description = "Retention period in days for system and flow log groups."
  type        = number
  default     = 14
}

variable "alert_email" {
  description = "Optional email address subscribed to the CloudWatch alerts SNS topic."
  type        = string
  default     = null
}
