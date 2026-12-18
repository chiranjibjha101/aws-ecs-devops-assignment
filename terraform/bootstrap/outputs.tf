output "state_bucket_names" {
  description = "Map of environment to S3 bucket name for Terraform remote state."
  value = {
    for env, bucket in aws_s3_bucket.tfstate : env => bucket.bucket
  }
}

output "ecr_repository_url" {
  description = "ECR repository URL for application images."
  value       = aws_ecr_repository.app.repository_url
}

output "ecr_repository_name" {
  description = "ECR repository name."
  value       = aws_ecr_repository.app.name
}

output "github_oidc_provider_arn" {
  description = "ARN of the GitHub Actions OIDC provider."
  value       = aws_iam_openid_connect_provider.github.arn
}

output "deploy_role_arns" {
  description = "Map of environment to GitHub Actions IAM deploy role ARN."
  value = {
    for env, role in aws_iam_role.github_deploy : env => role.arn
  }
}

output "ci_alerts_topic_arn" {
  description = "SNS topic ARN for GitHub Actions failure email alerts."
  value       = aws_sns_topic.ci_alerts.arn
}

output "ci_notify_role_arn" {
  description = "Least-privilege GitHub OIDC role ARN for publishing CI failure emails."
  value       = aws_iam_role.ci_notify.arn
}
