variable "context" {
  description = "cloudposse/label/null context object."
  type        = any
}

variable "db_subnet_group_name" {
  description = "Database subnet group name from the network module."
  type        = string
}

variable "vpc_security_group_ids" {
  description = "Security group IDs attached to the RDS instance."
  type        = list(string)
}

variable "engine_version" {
  description = "PostgreSQL engine version."
  type        = string
  default     = "17.12"
}

variable "parameter_group_family" {
  description = "RDS parameter group family matching engine_version."
  type        = string
  default     = "postgres17"
}

variable "instance_class" {
  description = "RDS instance class."
  type        = string
  default     = "db.t4g.micro"
}

variable "allocated_storage" {
  description = "Initial allocated storage in GiB."
  type        = number
  default     = 20
}

variable "max_allocated_storage" {
  description = "Upper bound for storage autoscaling in GiB."
  type        = number
  default     = 50
}

variable "db_name" {
  description = "Initial database name."
  type        = string
  default     = "appdb"
}

variable "db_username" {
  description = "Master database username."
  type        = string
  default     = "appadmin"
}

variable "multi_az" {
  description = "Enable Multi-AZ standby deployment."
  type        = bool
  default     = false
}

variable "backup_retention_period" {
  description = "Days to retain automated RDS backups."
  type        = number
  default     = 1
}

variable "deletion_protection" {
  description = "Prevent accidental DB instance deletion."
  type        = bool
  default     = false
}

variable "skip_final_snapshot" {
  description = "Skip final snapshot on destroy (true for staging, false for prod)."
  type        = bool
  default     = true
}

variable "apply_immediately" {
  description = "Apply DB modifications immediately instead of during maintenance window."
  type        = bool
  default     = true
}
