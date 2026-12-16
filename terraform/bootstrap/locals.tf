data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

locals {
  account_id = data.aws_caller_identity.current.account_id
  region     = data.aws_region.current.region

  state_bucket_name = "${var.project_name}-tfstate-${local.account_id}-${local.region}"
  ecr_repo_name     = "${var.project_name}-api"

  # Separate OIDC roles per environment so prod requires GitHub's protected environment claim.
  deploy_roles = {
    staging = {
      subjects = [
        "repo:${var.github_repo}:ref:refs/heads/main",
        "repo:${var.github_repo}:environment:staging",
      ]
      allow_ecr_push = true
      ecs_resources = [
        "arn:aws:ecs:${local.region}:${local.account_id}:cluster/${var.project_name}-staging*",
        "arn:aws:ecs:${local.region}:${local.account_id}:service/${var.project_name}-staging*/*",
      ]
      pass_role_arn = "arn:aws:iam::${local.account_id}:role/${var.project_name}-staging-ecs-*"
    }
    prod = {
      subjects = [
        "repo:${var.github_repo}:environment:production",
      ]
      allow_ecr_push = false
      ecs_resources = [
        "arn:aws:ecs:${local.region}:${local.account_id}:cluster/${var.project_name}-prod*",
        "arn:aws:ecs:${local.region}:${local.account_id}:service/${var.project_name}-prod*/*",
      ]
      pass_role_arn = "arn:aws:iam::${local.account_id}:role/${var.project_name}-prod-ecs-*"
    }
  }

  budget_notifications = [
    {
      threshold         = 80
      notification_type = "ACTUAL"
    },
    {
      threshold         = 100
      notification_type = "ACTUAL"
    },
    {
      threshold         = 100
      notification_type = "FORECASTED"
    },
  ]
}
