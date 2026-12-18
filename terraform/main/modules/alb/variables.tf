variable "context" {
  description = "cloudposse/label/null context object."
  type        = any
}

variable "vpc_id" {
  description = "VPC ID for the target group."
  type        = string
}

variable "public_subnet_ids" {
  description = "Public subnet IDs where the ALB is placed."
  type        = list(string)
}

variable "alb_security_group_id" {
  description = "Security group ID attached to the ALB."
  type        = string
}

variable "app_port" {
  description = "Container HTTP port for the target group."
  type        = number
  default     = 8080
}

variable "health_check_path" {
  description = "HTTP path for ALB target health checks."
  type        = string
  default     = "/health"
}

variable "deletion_protection" {
  description = "Enable ALB deletion protection."
  type        = bool
  default     = false
}

variable "access_logs_force_destroy" {
  description = "Allow destroying the ALB access logs bucket when non-empty (true for staging)."
  type        = bool
  default     = true
}

variable "access_logs_retention_days" {
  description = "Days before ALB access logs expire in S3."
  type        = number
  default     = 30
}

variable "acm_certificate_arn" {
  description = "Optional ACM certificate ARN to enable HTTPS (443) and HTTP->HTTPS redirect."
  type        = string
  default     = null
}

variable "enable_waf" {
  description = "Attach an AWS WAFv2 Web ACL to the ALB."
  type        = bool
  default     = false
}
