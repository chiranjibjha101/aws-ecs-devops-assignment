module "label" {
  source  = "cloudposse/label/null"
  version = "0.25.0"

  context    = var.context
  attributes = ["rds"]
}

locals {
  pg_parameters = {
    "rds.force_ssl" = {
      value        = "1"
      apply_method = "pending-reboot"
    }
    "log_connections" = {
      value        = "1"
      apply_method = "immediate"
    }
    "log_disconnections" = {
      value        = "1"
      apply_method = "immediate"
    }
    "log_min_duration_statement" = {
      value        = "500"
      apply_method = "immediate"
    }
  }
}
