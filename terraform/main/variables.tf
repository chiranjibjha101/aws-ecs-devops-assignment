variable "aws_region" {
  description = "AWS region to deploy into."
  type        = string
  default     = "ap-south-1"
}

variable "namespace" {
  description = "Null-label namespace."
  type        = string
  default     = "ecs"
}

variable "environment" {
  description = "Environment name (staging or prod)."
  type        = string

  validation {
    condition     = contains(["staging", "prod"], var.environment)
    error_message = "environment must be either 'staging' or 'prod'."
  }
}

variable "name" {
  description = "Null-label stack name."
  type        = string
  default     = "devops"
}

variable "vpc_cidr" {
  description = "VPC IPv4 CIDR block."
  type        = string
}

variable "az_count" {
  description = "Number of availability zones to use."
  type        = number
  default     = 2
}

variable "enable_nat_gateway" {
  description = "Provision NAT Gateway(s) for private app subnets."
  type        = bool
  default     = true
}

variable "single_nat_gateway" {
  description = "Share one NAT Gateway across AZs (true for staging, false for prod HA)."
  type        = bool
  default     = true
}

variable "app_port" {
  description = "Application container HTTP port."
  type        = number
  default     = 8080
}

variable "db_port" {
  description = "PostgreSQL port."
  type        = number
  default     = 5432
}

variable "db_instance_class" {
  description = "RDS instance class."
  type        = string
  default     = "db.t3.micro"
}

variable "db_allocated_storage" {
  description = "Initial RDS storage in GiB."
  type        = number
  default     = 20
}

variable "db_max_allocated_storage" {
  description = "Maximum RDS autoscaled storage in GiB."
  type        = number
  default     = 50
}

variable "db_name" {
  description = "PostgreSQL database name."
  type        = string
  default     = "appdb"
}

variable "db_username" {
  description = "PostgreSQL master username."
  type        = string
  default     = "appadmin"
}

variable "db_multi_az" {
  description = "Enable Multi-AZ standby for RDS."
  type        = bool
  default     = false
}

variable "db_backup_retention_period" {
  description = "Automated RDS backup retention in days."
  type        = number
  default     = 1
}

variable "db_deletion_protection" {
  description = "Protect RDS instance from accidental deletion."
  type        = bool
  default     = false
}

variable "db_skip_final_snapshot" {
  description = "Skip final DB snapshot on destroy."
  type        = bool
  default     = true
}

variable "db_apply_immediately" {
  description = "Apply RDS changes immediately."
  type        = bool
  default     = true
}

variable "ecr_repository_name" {
  description = "Shared ECR repository name created by bootstrap."
  type        = string
  default     = "ecs-shared-devops-api"
}

variable "app_image_tag" {
  description = "Initial container image tag deployed by Terraform."
  type        = string
  default     = "v0.1.0"
}

variable "alb_deletion_protection" {
  description = "Enable deletion protection on the ALB."
  type        = bool
  default     = false
}

variable "ecs_task_cpu" {
  description = "Fargate CPU units."
  type        = number
  default     = 256
}

variable "ecs_task_memory" {
  description = "Fargate memory in MiB."
  type        = number
  default     = 512
}

variable "ecs_desired_count" {
  description = "Number of ECS tasks to run."
  type        = number
  default     = 1
}

variable "ecs_container_insights" {
  description = "Enable CloudWatch Container Insights on ECS cluster."
  type        = bool
  default     = true
}

variable "log_retention_days" {
  description = "CloudWatch Logs retention period in days."
  type        = number
  default     = 14
}

variable "alb_access_logs_force_destroy" {
  description = "Allow destroying non-empty ALB access logs bucket (true for staging)."
  type        = bool
  default     = true
}

variable "alert_email" {
  description = "Optional email address subscribed to CloudWatch alarm SNS topic."
  type        = string
  default     = null
}

variable "ecs_min_capacity" {
  description = "Minimum ECS task count for autoscaling."
  type        = number
  default     = 1
}

variable "ecs_max_capacity" {
  description = "Maximum ECS task count for autoscaling."
  type        = number
  default     = 4
}

variable "acm_certificate_arn" {
  description = "Optional ACM certificate ARN for ALB HTTPS listener."
  type        = string
  default     = null
}

variable "enable_waf" {
  description = "Attach AWS WAFv2 Web ACL to the ALB."
  type        = bool
  default     = false
}
