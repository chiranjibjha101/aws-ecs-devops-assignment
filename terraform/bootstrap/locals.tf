data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

locals {
  account_id   = data.aws_caller_identity.current.account_id
  region       = data.aws_region.current.region
  environments = toset(["staging", "prod"])

  github_owner          = split("/", var.github_repo)[0]
  github_repo_name      = split("/", var.github_repo)[1]
  has_immutable_ids     = var.github_owner_id != "" && var.github_repo_id != ""
  github_repo_immutable = local.has_immutable_ids ? "${local.github_owner}@${var.github_owner_id}/${local.github_repo_name}@${var.github_repo_id}" : null

  repo_prefixes = compact([
    "repo:${var.github_repo}",
    local.github_repo_immutable != null ? "repo:${local.github_repo_immutable}" : "",
  ])

  # Separate OIDC roles per environment so prod requires GitHub's protected environment claim.
  deploy_roles = {
    staging = {
      subjects = flatten([
        for prefix in local.repo_prefixes : [
          "${prefix}:ref:refs/heads/main",
          "${prefix}:environment:staging",
        ]
      ])
      allow_ecr_push = true
      ecs_resources = [
        "arn:aws:ecs:${local.region}:${local.account_id}:cluster/${var.namespace}-staging-${var.name}*",
        "arn:aws:ecs:${local.region}:${local.account_id}:service/${var.namespace}-staging-${var.name}*/*",
      ]
      pass_role_arn = "arn:aws:iam::${local.account_id}:role/${var.namespace}-staging-${var.name}-ecs-*"
    }
    prod = {
      subjects = [
        for prefix in local.repo_prefixes : "${prefix}:environment:production"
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
