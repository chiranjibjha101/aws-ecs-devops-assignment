data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

locals {
  account_id   = data.aws_caller_identity.current.account_id
  region       = data.aws_region.current.region
  environments = toset(["staging", "prod"])

  # Separate OIDC roles per environment so prod requires GitHub's protected environment claim.
  deploy_roles = {
    staging = {
      subjects = [
        "repo:${var.github_repo}:ref:refs/heads/main",
        "repo:${var.github_repo}:environment:staging",
      ]
      allow_ecr_push = true
      ecs_resources = [
        "arn:aws:ecs:${local.region}:${local.account_id}:cluster/${var.namespace}-staging-${var.name}*",
        "arn:aws:ecs:${local.region}:${local.account_id}:service/${var.namespace}-staging-${var.name}*/*",
      ]
      pass_role_arn = "arn:aws:iam::${local.account_id}:role/${var.namespace}-staging-${var.name}-ecs-*"
    }
    prod = {
      subjects = [
        "repo:${var.github_repo}:environment:production",
      ]
      allow_ecr_push = false
      ecs_resources = [
        "arn:aws:ecs:${local.region}:${local.account_id}:cluster/${var.namespace}-prod-${var.name}*",
        "arn:aws:ecs:${local.region}:${local.account_id}:service/${var.namespace}-prod-${var.name}*/*",
      ]
      pass_role_arn = "arn:aws:iam::${local.account_id}:role/${var.namespace}-prod-${var.name}-ecs-*"
    }
  }
}
