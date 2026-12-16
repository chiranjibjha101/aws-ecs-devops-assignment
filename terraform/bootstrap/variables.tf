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

variable "ecr_image_retention_count" {
  description = "Number of tagged images to retain in ECR."
  type        = number
  default     = 20
}
