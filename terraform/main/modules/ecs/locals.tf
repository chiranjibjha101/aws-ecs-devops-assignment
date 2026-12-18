module "cluster_label" {
  source  = "cloudposse/label/null"
  version = "0.25.0"

  context    = var.context
  attributes = ["cluster"]
}

module "app_label" {
  source  = "cloudposse/label/null"
  version = "0.25.0"

  context    = var.context
  attributes = ["api"]
}

module "ecs_role_label" {
  source   = "cloudposse/label/null"
  version  = "0.25.0"
  for_each = local.ecs_roles

  context    = var.context
  attributes = ["ecs", each.key]
}

locals {
  ecs_roles = {
    exec = {
      description = "ECS task execution role for ECR pulls, CloudWatch logs, and DB secret lookup."
    }
    task = {
      description = "ECS application task role with least-privilege runtime permissions."
    }
  }

  container_env = [
    { name = "APP_ENV", value = var.environment },
    { name = "GIT_SHA", value = var.image_tag },
    { name = "DB_HOST", value = var.db_address },
    { name = "DB_PORT", value = tostring(var.db_port) },
    { name = "DB_NAME", value = var.db_name },
    { name = "DB_SSLMODE", value = "verify-full" },
  ]

  container_secrets = [
    { name = "DB_USER", valueFrom = "${var.db_secret_arn}:username::" },
    { name = "DB_PASSWORD", valueFrom = "${var.db_secret_arn}:password::" },
  ]

  autoscaling_policies = {
    cpu = {
      metric_type  = "ECSServiceAverageCPUUtilization"
      target_value = 70
    }
    memory = {
      metric_type  = "ECSServiceAverageMemoryUtilization"
      target_value = 75
    }
  }
}
