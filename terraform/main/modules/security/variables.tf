variable "context" {
  description = "cloudposse/label/null context object."
  type        = any
}

variable "vpc_id" {
  description = "VPC ID where security groups and NACLs are created."
  type        = string
}

variable "vpc_cidr" {
  description = "VPC CIDR block."
  type        = string
}

variable "public_subnet_ids" {
  description = "Public subnet IDs."
  type        = list(string)
}

variable "private_subnet_ids" {
  description = "Private application subnet IDs."
  type        = list(string)
}

variable "database_subnet_ids" {
  description = "Isolated database subnet IDs."
  type        = list(string)
}

variable "public_subnet_cidrs" {
  description = "Public subnet CIDR blocks."
  type        = list(string)
}

variable "private_subnet_cidrs" {
  description = "Private application subnet CIDR blocks."
  type        = list(string)
}

variable "database_subnet_cidrs" {
  description = "Isolated database subnet CIDR blocks."
  type        = list(string)
}

variable "app_port" {
  description = "Application container port."
  type        = number
  default     = 8080
}

variable "db_port" {
  description = "PostgreSQL port."
  type        = number
  default     = 5432
}
