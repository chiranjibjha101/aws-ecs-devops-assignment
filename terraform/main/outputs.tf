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

output "db_instance_id" {
  description = "RDS instance identifier."
  value       = module.rds.db_instance_id
}

output "db_endpoint" {
  description = "RDS connection endpoint."
  value       = module.rds.db_endpoint
}

output "db_address" {
  description = "RDS hostname."
  value       = module.rds.db_address
}

output "db_port" {
  description = "RDS port."
  value       = module.rds.db_port
}

output "db_name" {
  description = "RDS database name."
  value       = module.rds.db_name
}

output "db_master_user_secret_arn" {
  description = "Secrets Manager ARN for RDS-managed credentials."
  value       = module.rds.master_user_secret_arn
}

output "alb_dns_name" {
  description = "Public DNS name of the ALB."
  value       = module.alb.alb_dns_name
}

output "alb_arn_suffix" {
  description = "ALB ARN suffix for CloudWatch metrics."
  value       = module.alb.alb_arn_suffix
}

output "target_group_arn_suffix" {
  description = "Target group ARN suffix for CloudWatch metrics."
  value       = module.alb.target_group_arn_suffix
}

output "ecs_cluster_name" {
  description = "ECS cluster name."
  value       = module.ecs.cluster_name
}

output "ecs_service_name" {
  description = "ECS service name."
  value       = module.ecs.service_name
}

output "ecs_task_definition_family" {
  description = "ECS task definition family."
  value       = module.ecs.task_definition_family
}

output "ecs_log_group_name" {
  description = "CloudWatch log group name for API logs."
  value       = module.ecs.log_group_name
}

output "alb_access_logs_bucket" {
  description = "S3 bucket storing ALB access logs."
  value       = module.alb.access_logs_bucket
}

output "dashboard_names" {
  description = "CloudWatch dashboard names."
  value       = module.observability.dashboard_names
}

output "system_log_group_names" {
  description = "CloudWatch log group names for VPC Flow Logs and ECS events."
  value       = module.observability.log_group_names
}

output "alerts_topic_arn" {
  description = "SNS topic ARN for CloudWatch alarms."
  value       = module.observability.alerts_topic_arn
}
