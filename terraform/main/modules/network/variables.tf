variable "context" {
  description = "cloudposse/label/null context object."
  type        = any
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC."
  type        = string
}

variable "azs" {
  description = "Availability zones to span."
  type        = list(string)
}

variable "public_subnet_cidrs" {
  description = "CIDR blocks for public subnets (ALB and NAT)."
  type        = list(string)
}

variable "private_subnet_cidrs" {
  description = "CIDR blocks for private application subnets (ECS)."
  type        = list(string)
}

variable "database_subnet_cidrs" {
  description = "CIDR blocks for isolated data subnets (RDS)."
  type        = list(string)
}

variable "enable_nat_gateway" {
  description = "Whether to provision NAT Gateway(s) for app subnets."
  type        = bool
  default     = true
}

variable "single_nat_gateway" {
  description = "Use one shared NAT Gateway (staging) or one per AZ (prod)."
  type        = bool
  default     = true
}
