data "aws_iam_policy_document" "ecs_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ecs-tasks.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "ecs" {
  for_each = local.ecs_roles

  name               = module.ecs_role_label[each.key].id
  description        = each.value.description
  assume_role_policy = data.aws_iam_policy_document.ecs_assume_role.json
  tags               = module.ecs_role_label[each.key].tags
}

resource "aws_iam_role_policy_attachment" "ecs_exec_managed" {
  role       = aws_iam_role.ecs["exec"].name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

data "aws_iam_policy_document" "exec_db_secret" {
  statement {
    sid       = "ReadRDSMasterSecret"
    effect    = "Allow"
    actions   = ["secretsmanager:GetSecretValue"]
    resources = [var.db_secret_arn]
  }
}

resource "aws_iam_role_policy" "exec_db_secret" {
  name   = "${module.ecs_role_label["exec"].id}-db-secret"
  role   = aws_iam_role.ecs["exec"].id
  policy = data.aws_iam_policy_document.exec_db_secret.json
}
