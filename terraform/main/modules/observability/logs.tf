resource "aws_cloudwatch_log_group" "this" {
  for_each = local.log_groups

  name              = each.value.name
  retention_in_days = var.log_retention_days
  tags              = module.label.tags
}

data "aws_iam_policy_document" "vpc_flow_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "vpc_flow_logs" {
  name               = module.flow_label.id
  assume_role_policy = data.aws_iam_policy_document.vpc_flow_assume_role.json
  tags               = module.flow_label.tags
}

data "aws_iam_policy_document" "vpc_flow_logs" {
  statement {
    effect = "Allow"
    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogGroups",
      "logs:DescribeLogStreams",
    ]
    resources = ["${aws_cloudwatch_log_group.this["vpc_flow"].arn}:*"]
  }
}

resource "aws_iam_role_policy" "vpc_flow_logs" {
  name   = module.flow_label.id
  role   = aws_iam_role.vpc_flow_logs.id
  policy = data.aws_iam_policy_document.vpc_flow_logs.json
}

resource "aws_flow_log" "vpc" {
  vpc_id               = var.vpc_id
  traffic_type         = "ALL"
  log_destination_type = "cloud-watch-logs"
  log_destination      = aws_cloudwatch_log_group.this["vpc_flow"].arn
  iam_role_arn         = aws_iam_role.vpc_flow_logs.arn
  tags                 = module.flow_label.tags

  depends_on = [
    aws_cloudwatch_log_group.this,
    aws_iam_role_policy.vpc_flow_logs,
  ]
}

data "aws_iam_policy_document" "ecs_events_logs" {
  statement {
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["events.amazonaws.com", "delivery.logs.amazonaws.com"]
    }

    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
    ]

    resources = ["${aws_cloudwatch_log_group.this["ecs_events"].arn}:*"]
  }
}

resource "aws_cloudwatch_log_resource_policy" "ecs_events" {
  policy_name     = module.events_label.id
  policy_document = data.aws_iam_policy_document.ecs_events_logs.json
}

resource "aws_cloudwatch_event_rule" "ecs_events" {
  name        = module.events_label.id
  description = "Capture ECS task state changes and service actions for centralized system logs."
  tags        = module.events_label.tags

  event_pattern = jsonencode({
    source      = ["aws.ecs"]
    detail-type = ["ECS Task State Change", "ECS Service Action"]
    detail = {
      clusterArn = [var.ecs_cluster_arn]
    }
  })
}

resource "aws_cloudwatch_event_target" "ecs_events" {
  rule      = aws_cloudwatch_event_rule.ecs_events.name
  target_id = "ecs-events-cw-logs"
  arn       = aws_cloudwatch_log_group.this["ecs_events"].arn

  depends_on = [
    aws_cloudwatch_log_group.this,
    aws_cloudwatch_log_resource_policy.ecs_events,
  ]
}
