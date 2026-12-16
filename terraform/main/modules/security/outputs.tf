output "security_group_ids" {
  description = "Map of tier to security group ID."
  value = {
    for tier, sg in aws_security_group.this : tier => sg.id
  }
}

output "nacl_ids" {
  description = "Map of tier to network ACL ID."
  value = {
    for tier, nacl in aws_network_acl.this : tier => nacl.id
  }
}
