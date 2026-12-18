resource "aws_cloudwatch_dashboard" "this" {
  for_each = local.dashboards

  dashboard_name = each.value.name
  dashboard_body = each.value.body
}
