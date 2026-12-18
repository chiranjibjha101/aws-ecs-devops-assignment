variable "aws_region" {
  description = "AWS region where bootstrap resources and state bucket live."
  type        = string
  default     = "ap-south-1"
}

variable "namespace" {
  description = "Null-label namespace (short project prefix)."
  type        = string
  default     = "ecs"
}

variable "name" {
  description = "Null-label application/stack name."
  type        = string
  default     = "devops"
}

variable "github_repo" {
  description = "GitHub repository allowed to assume deploy roles via OIDC (owner/repo)."
  type        = string
  default     = "chiranjibjha101/aws-ecs-devops-assignment"
}

variable "github_owner_id" {
  description = "Numeric GitHub owner ID for immutable OIDC sub claims (optional)."
  type        = string
  default     = "118053823"
}

variable "github_repo_id" {
  description = "Numeric GitHub repository ID for immutable OIDC sub claims (optional)."
  type        = string
  default     = "1500934156"
}

variable "ecr_image_retention_count" {
  description = "Number of tagged images to retain in ECR."
  type        = number
  default     = 20
}

variable "ci_alert_email" {
  description = "Email address for CI/CD failure notifications via SNS."
  type        = string
  default     = "chiranjibjha1999@gmail.com"
}
