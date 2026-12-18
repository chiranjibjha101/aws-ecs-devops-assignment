module "network" {
  source = "./modules/network"

  context               = module.label.context
  vpc_cidr              = var.vpc_cidr
  azs                   = local.azs
  public_subnet_cidrs   = local.public_subnet_cidrs
  private_subnet_cidrs  = local.private_subnet_cidrs
  database_subnet_cidrs = local.database_subnet_cidrs
  enable_nat_gateway    = var.enable_nat_gateway
  single_nat_gateway    = var.single_nat_gateway
}

module "security" {
  source = "./modules/security"

  context               = module.label.context
  vpc_id                = module.network.vpc_id
  vpc_cidr              = var.vpc_cidr
  public_subnet_ids     = module.network.public_subnet_ids
  private_subnet_ids    = module.network.private_subnet_ids
  database_subnet_ids   = module.network.database_subnet_ids
  public_subnet_cidrs   = local.public_subnet_cidrs
  private_subnet_cidrs  = local.private_subnet_cidrs
  database_subnet_cidrs = local.database_subnet_cidrs
  app_port              = var.app_port
  db_port               = var.db_port

  depends_on = [module.network]
}

module "rds" {
  source = "./modules/rds"

  context                 = module.label.context
  db_subnet_group_name    = module.network.database_subnet_group_name
  vpc_security_group_ids  = [module.security.security_group_ids["rds"]]
  instance_class          = var.db_instance_class
  allocated_storage       = var.db_allocated_storage
  max_allocated_storage   = var.db_max_allocated_storage
  db_name                 = var.db_name
  db_username             = var.db_username
  multi_az                = var.db_multi_az
  backup_retention_period = var.db_backup_retention_period
  deletion_protection     = var.db_deletion_protection
  skip_final_snapshot     = var.db_skip_final_snapshot
  apply_immediately       = var.db_apply_immediately

  depends_on = [module.network, module.security]
}

module "alb" {
  source = "./modules/alb"

  context                   = module.label.context
  vpc_id                    = module.network.vpc_id
  public_subnet_ids         = module.network.public_subnet_ids
  alb_security_group_id     = module.security.security_group_ids["alb"]
  app_port                  = var.app_port
  deletion_protection       = var.alb_deletion_protection
  access_logs_force_destroy = var.alb_access_logs_force_destroy
  acm_certificate_arn       = var.acm_certificate_arn
  enable_waf                = var.enable_waf

  depends_on = [module.network, module.security]
}

module "ecs" {
  source = "./modules/ecs"

  context               = module.label.context
  environment           = var.environment
  aws_region            = var.aws_region
  private_subnet_ids    = module.network.private_subnet_ids
  app_security_group_id = module.security.security_group_ids["app"]
  target_group_arn      = module.alb.target_group_arn
  ecr_repository_url    = data.aws_ecr_repository.app.repository_url
  image_tag             = var.app_image_tag
  app_port              = var.app_port
  task_cpu              = var.ecs_task_cpu
  task_memory           = var.ecs_task_memory
  desired_count         = var.ecs_desired_count
  min_capacity          = var.ecs_min_capacity
  max_capacity          = var.ecs_max_capacity
  container_insights    = var.ecs_container_insights
  log_retention_days    = var.log_retention_days
  db_address            = module.rds.db_address
  db_port               = module.rds.db_port
  db_name               = module.rds.db_name
  db_secret_arn         = module.rds.master_user_secret_arn

  depends_on = [module.network, module.security, module.rds, module.alb]
}

module "observability" {
  source = "./modules/observability"

  context                 = module.label.context
  aws_region              = var.aws_region
  vpc_id                  = module.network.vpc_id
  alb_arn_suffix          = module.alb.alb_arn_suffix
  target_group_arn_suffix = module.alb.target_group_arn_suffix
  ecs_cluster_name        = module.ecs.cluster_name
  ecs_cluster_arn         = module.ecs.cluster_arn
  ecs_service_name        = module.ecs.service_name
  ecs_log_group_name      = module.ecs.log_group_name
  db_instance_id          = module.rds.db_instance_id
  log_retention_days      = var.log_retention_days
  alert_email             = var.alert_email

  depends_on = [module.network, module.alb, module.ecs, module.rds]
}
