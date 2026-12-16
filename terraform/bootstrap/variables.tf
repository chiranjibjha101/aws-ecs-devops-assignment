variable "aws_region" {
  description = "AWS region where bootstrap resources and state bucket live."
  type        = string
  default     = "ap-south-1"
}

variable "project_name" {
  description = "Short project slug used in resource names."
  type        = string
  default     = "ecs-devops"
}

variable "github_repo" {
  description = "GitHub repository allowed to assume deploy roles via OIDC (owner/repo)."
  type        = string
  default     = "chiranjibjha101/aws-ecs-devops-assignment"
}

variable "budget_limit_usd" {
  description = "Monthly AWS spend threshold in USD before triggering alerts."
  type        = string
  default     = "25.00"
}

variable "budget_alert_email" {
  description = "Email address for AWS Budgets notifications."
  type        = string
}

variable "ecr_image_retention_count" {
  description = "Number of tagged images to retain in ECR."
  type        = number
  default     = 20
}
