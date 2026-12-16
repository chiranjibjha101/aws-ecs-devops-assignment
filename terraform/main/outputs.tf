output "vpc_id" {
  description = "VPC ID."
  value       = module.network.vpc_id
}

output "public_subnet_ids" {
  description = "Public subnet IDs."
  value       = module.network.public_subnet_ids
}

output "private_subnet_ids" {
  description = "Private application subnet IDs."
  value       = module.network.private_subnet_ids
}

output "database_subnet_ids" {
  description = "Isolated database subnet IDs."
  value       = module.network.database_subnet_ids
}

output "database_subnet_group_name" {
  description = "RDS DB subnet group name."
  value       = module.network.database_subnet_group_name
}

output "security_group_ids" {
  description = "Security group IDs by tier."
  value       = module.security.security_group_ids
}

output "nacl_ids" {
  description = "Network ACL IDs by tier."
  value       = module.security.nacl_ids
}
