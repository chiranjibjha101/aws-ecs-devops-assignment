module "label" {
  source  = "cloudposse/label/null"
  version = "0.25.0"

  namespace   = var.namespace
  environment = "shared"
  name        = var.name

  tags = {
    ManagedBy = "terraform"
    Stack     = "bootstrap"
  }
}

module "state_bucket_label" {
  source   = "cloudposse/label/null"
  version  = "0.25.0"
  for_each = local.environments

  context         = module.label.context
  environment     = each.key
  attributes      = ["tfstate", local.account_id, local.region]
  id_length_limit = 63
}

module "ecr_label" {
  source  = "cloudposse/label/null"
  version = "0.25.0"

  context    = module.label.context
  attributes = ["api"]
}

module "ci_alerts_label" {
  source  = "cloudposse/label/null"
  version = "0.25.0"

  context    = module.label.context
  attributes = ["ci", "alerts"]
}

module "deploy_role_label" {
  source   = "cloudposse/label/null"
  version  = "0.25.0"
  for_each = local.deploy_roles

  context     = module.label.context
  environment = each.key
  attributes  = ["github", "deploy"]
}
