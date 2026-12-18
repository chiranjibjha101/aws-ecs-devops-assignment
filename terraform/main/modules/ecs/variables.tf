variable "context" {
  description = "cloudposse/label/null context object."
  type        = any
}

variable "environment" {
  description = "Environment name (staging or prod)."
  type        = string
}

variable "aws_region" {
  description = "AWS region for CloudWatch awslogs driver."
  type        = string
}

variable "private_subnet_ids" {
  description = "Private application subnet IDs for ECS tasks."
  type        = list(string)
}

variable "app_security_group_id" {
  description = "Security group ID attached to ECS tasks."
  type        = string
}

variable "target_group_arn" {
  description = "ALB target group ARN."
  type        = string
}

variable "ecr_repository_url" {
  description = "ECR repository URL."
  type        = string
}

variable "image_tag" {
  description = "Initial container image tag in ECR."
  type        = string
}

variable "app_port" {
  description = "Container listening port."
  type        = number
  default     = 8080
}

variable "task_cpu" {
  description = "Fargate task CPU units (e.g. 256, 512)."
  type        = number
  default     = 256
}

variable "task_memory" {
  description = "Fargate task memory in MiB (e.g. 512, 1024)."
  type        = number
  default     = 512
}

variable "desired_count" {
  description = "Desired number of running ECS tasks."
  type        = number
  default     = 1
}

variable "min_capacity" {
  description = "Minimum ECS task count for autoscaling."
  type        = number
  default     = 1
}

variable "max_capacity" {
  description = "Maximum ECS task count for autoscaling."
  type        = number
  default     = 4
}

variable "container_insights" {
  description = "Enable CloudWatch Container Insights on the ECS cluster."
  type        = bool
  default     = true
}

variable "log_retention_days" {
  description = "CloudWatch log retention in days."
  type        = number
  default     = 14
}

variable "db_address" {
  description = "RDS hostname."
  type        = string
}

variable "db_port" {
  description = "RDS PostgreSQL port."
  type        = number
  default     = 5432
}

variable "db_name" {
  description = "PostgreSQL database name."
  type        = string
}

variable "db_secret_arn" {
  description = "Secrets Manager ARN holding RDS master credentials."
  type        = string
}
