resource "aws_security_group" "this" {
  for_each = local.security_groups

  name        = module.sg_label[each.key].id
  description = each.value.description
  vpc_id      = var.vpc_id
  tags        = module.sg_label[each.key].tags

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_vpc_security_group_ingress_rule" "this" {
  for_each = local.sg_ingress_rules

  security_group_id            = aws_security_group.this[each.value.sg_key].id
  description                  = each.value.description
  ip_protocol                  = each.value.ip_protocol
  from_port                    = each.value.from_port
  to_port                      = each.value.to_port
  cidr_ipv4                    = each.value.cidr_ipv4
  referenced_security_group_id = each.value.referenced_sg_key != null ? aws_security_group.this[each.value.referenced_sg_key].id : null
  tags                         = merge(module.label.tags, { Name = each.key })

  depends_on = [aws_security_group.this]
}

resource "aws_vpc_security_group_egress_rule" "this" {
  for_each = local.sg_egress_rules

  security_group_id            = aws_security_group.this[each.value.sg_key].id
  description                  = each.value.description
  ip_protocol                  = each.value.ip_protocol
  from_port                    = each.value.from_port
  to_port                      = each.value.to_port
  cidr_ipv4                    = each.value.cidr_ipv4
  referenced_security_group_id = each.value.referenced_sg_key != null ? aws_security_group.this[each.value.referenced_sg_key].id : null
  tags                         = merge(module.label.tags, { Name = each.key })

  depends_on = [aws_security_group.this]
}
