data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

data "aws_elb_service_account" "main" {}

module "alb_label" {
  source  = "cloudposse/label/null"
  version = "0.25.0"

  context         = var.context
  attributes      = ["alb"]
  id_length_limit = 32
}

module "tg_label" {
  source  = "cloudposse/label/null"
  version = "0.25.0"

  context         = var.context
  attributes      = ["tg"]
  id_length_limit = 32
}

module "alb_logs_label" {
  source  = "cloudposse/label/null"
  version = "0.25.0"

  context         = var.context
  attributes      = ["alb", "logs", data.aws_caller_identity.current.account_id, data.aws_region.current.region]
  id_length_limit = 63
}

module "waf_label" {
  source  = "cloudposse/label/null"
  version = "0.25.0"

  context    = var.context
  attributes = ["waf"]
}

locals {
  waf_managed_rules = [
    {
      name     = "AWSManagedRulesCommonRuleSet"
      priority = 10
    },
    {
      name     = "AWSManagedRulesKnownBadInputsRuleSet"
      priority = 20
    },
  ]
}
