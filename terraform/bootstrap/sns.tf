resource "aws_sns_topic" "ci_alerts" {
  name = module.ci_alerts_label.id
  tags = module.ci_alerts_label.tags
}

resource "aws_sns_topic_subscription" "ci_alerts_email" {
  topic_arn = aws_sns_topic.ci_alerts.arn
  protocol  = "email"
  endpoint  = var.ci_alert_email
}

data "aws_iam_policy_document" "ci_notify_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringLike"
      variable = "token.actions.githubusercontent.com:sub"
      values = flatten([
        for prefix in local.repo_prefixes : [
          "${prefix}:pull_request",
          "${prefix}:ref:refs/heads/main",
        ]
      ])
    }
  }
}

resource "aws_iam_role" "ci_notify" {
  name               = "${module.ci_alerts_label.id}-role"
  assume_role_policy = data.aws_iam_policy_document.ci_notify_assume_role.json
  tags               = module.ci_alerts_label.tags
}

data "aws_iam_policy_document" "ci_notify" {
  statement {
    sid       = "PublishCIAlerts"
    effect    = "Allow"
    actions   = ["sns:Publish"]
    resources = [aws_sns_topic.ci_alerts.arn]
  }
}

resource "aws_iam_role_policy" "ci_notify" {
  name   = "${module.ci_alerts_label.id}-publish"
  role   = aws_iam_role.ci_notify.id
  policy = data.aws_iam_policy_document.ci_notify.json
}
