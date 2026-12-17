resource "aws_network_acl" "this" {
  for_each = local.nacls

  vpc_id     = var.vpc_id
  subnet_ids = each.value.subnet_ids
  tags       = module.nacl_label[each.key].tags
}

resource "aws_network_acl_rule" "this" {
  for_each = local.nacl_rules

  network_acl_id = aws_network_acl.this[each.value.tier].id
  rule_number    = each.value.rule_number
  egress         = each.value.egress
  protocol       = each.value.protocol
  rule_action    = "allow"
  cidr_block     = each.value.cidr_block
  from_port      = each.value.from_port
  to_port        = each.value.to_port

  depends_on = [aws_network_acl.this]
}
