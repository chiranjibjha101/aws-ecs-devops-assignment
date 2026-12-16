module "label" {
  source  = "cloudposse/label/null"
  version = "0.25.0"

  context = var.context
}

module "sg_label" {
  source   = "cloudposse/label/null"
  version  = "0.25.0"
  for_each = local.security_groups

  context    = module.label.context
  attributes = ["sg", each.key]
}

module "nacl_label" {
  source   = "cloudposse/label/null"
  version  = "0.25.0"
  for_each = local.nacls

  context    = module.label.context
  attributes = ["nacl", each.key]
}

locals {
  security_groups = {
    alb = {
      description = "ALB security group allowing HTTP/HTTPS from internet and forwarding to app."
    }
    app = {
      description = "ECS Fargate tasks security group allowing traffic from ALB only."
    }
    rds = {
      description = "RDS PostgreSQL security group allowing traffic from ECS tasks only."
    }
  }

  sg_ingress_rules = {
    alb_http = {
      sg_key            = "alb"
      description       = "HTTP from internet"
      ip_protocol       = "tcp"
      from_port         = 80
      to_port           = 80
      cidr_ipv4         = "0.0.0.0/0"
      referenced_sg_key = null
    }
    alb_https = {
      sg_key            = "alb"
      description       = "HTTPS from internet"
      ip_protocol       = "tcp"
      from_port         = 443
      to_port           = 443
      cidr_ipv4         = "0.0.0.0/0"
      referenced_sg_key = null
    }
    app_from_alb = {
      sg_key            = "app"
      description       = "App traffic from ALB"
      ip_protocol       = "tcp"
      from_port         = var.app_port
      to_port           = var.app_port
      cidr_ipv4         = null
      referenced_sg_key = "alb"
    }
    rds_from_app = {
      sg_key            = "rds"
      description       = "PostgreSQL from ECS tasks"
      ip_protocol       = "tcp"
      from_port         = var.db_port
      to_port           = var.db_port
      cidr_ipv4         = null
      referenced_sg_key = "app"
    }
  }

  sg_egress_rules = {
    alb_to_app = {
      sg_key            = "alb"
      description       = "Forward HTTP traffic to ECS tasks"
      ip_protocol       = "tcp"
      from_port         = var.app_port
      to_port           = var.app_port
      cidr_ipv4         = null
      referenced_sg_key = "app"
    }
    app_to_rds = {
      sg_key            = "app"
      description       = "PostgreSQL queries to RDS"
      ip_protocol       = "tcp"
      from_port         = var.db_port
      to_port           = var.db_port
      cidr_ipv4         = null
      referenced_sg_key = "rds"
    }
    app_to_https = {
      sg_key            = "app"
      description       = "HTTPS to ECR, Secrets Manager, and CloudWatch"
      ip_protocol       = "tcp"
      from_port         = 443
      to_port           = 443
      cidr_ipv4         = "0.0.0.0/0"
      referenced_sg_key = null
    }
  }

  nacls = {
    public = {
      subnet_ids = var.public_subnet_ids
    }
    app = {
      subnet_ids = var.private_subnet_ids
    }
    data = {
      subnet_ids = var.database_subnet_ids
    }
  }

  nacl_rule_specs = [
    # Public tier (ALB + NAT Gateway)
    { tier = "public", name = "http_in", egress = false, base_rule = 100, protocol = "tcp", from = 80, to = 80, cidrs = ["0.0.0.0/0"] },
    { tier = "public", name = "https_in", egress = false, base_rule = 110, protocol = "tcp", from = 443, to = 443, cidrs = ["0.0.0.0/0"] },
    { tier = "public", name = "ephemeral_in", egress = false, base_rule = 120, protocol = "tcp", from = 1024, to = 65535, cidrs = ["0.0.0.0/0"] },
    { tier = "public", name = "app_out", egress = true, base_rule = 100, protocol = "tcp", from = var.app_port, to = var.app_port, cidrs = var.private_subnet_cidrs },
    { tier = "public", name = "http_out", egress = true, base_rule = 110, protocol = "tcp", from = 80, to = 80, cidrs = ["0.0.0.0/0"] },
    { tier = "public", name = "https_out", egress = true, base_rule = 120, protocol = "tcp", from = 443, to = 443, cidrs = ["0.0.0.0/0"] },
    { tier = "public", name = "ephemeral_out", egress = true, base_rule = 130, protocol = "tcp", from = 1024, to = 65535, cidrs = ["0.0.0.0/0"] },

    # App tier (ECS Fargate tasks)
    { tier = "app", name = "alb_in", egress = false, base_rule = 100, protocol = "tcp", from = var.app_port, to = var.app_port, cidrs = var.public_subnet_cidrs },
    { tier = "app", name = "vpce_in", egress = false, base_rule = 110, protocol = "tcp", from = 443, to = 443, cidrs = [var.vpc_cidr] },
    { tier = "app", name = "ephemeral_in", egress = false, base_rule = 120, protocol = "tcp", from = 1024, to = 65535, cidrs = ["0.0.0.0/0"] },
    { tier = "app", name = "rds_out", egress = true, base_rule = 100, protocol = "tcp", from = var.db_port, to = var.db_port, cidrs = var.database_subnet_cidrs },
    { tier = "app", name = "https_out", egress = true, base_rule = 110, protocol = "tcp", from = 443, to = 443, cidrs = ["0.0.0.0/0"] },
    { tier = "app", name = "alb_return_out", egress = true, base_rule = 120, protocol = "tcp", from = 1024, to = 65535, cidrs = var.public_subnet_cidrs },
    { tier = "app", name = "vpc_return_out", egress = true, base_rule = 130, protocol = "tcp", from = 1024, to = 65535, cidrs = [var.vpc_cidr] },

    # Data tier (RDS PostgreSQL - isolated from internet)
    { tier = "data", name = "rds_from_app_in", egress = false, base_rule = 100, protocol = "tcp", from = var.db_port, to = var.db_port, cidrs = var.private_subnet_cidrs },
    { tier = "data", name = "rds_peer_in", egress = false, base_rule = 110, protocol = "tcp", from = var.db_port, to = var.db_port, cidrs = var.database_subnet_cidrs },
    { tier = "data", name = "rds_peer_ephemeral_in", egress = false, base_rule = 120, protocol = "tcp", from = 1024, to = 65535, cidrs = var.database_subnet_cidrs },
    { tier = "data", name = "rds_to_app_out", egress = true, base_rule = 100, protocol = "tcp", from = 1024, to = 65535, cidrs = var.private_subnet_cidrs },
    { tier = "data", name = "rds_peer_out", egress = true, base_rule = 110, protocol = "tcp", from = var.db_port, to = var.db_port, cidrs = var.database_subnet_cidrs },
    { tier = "data", name = "rds_peer_ephemeral_out", egress = true, base_rule = 120, protocol = "tcp", from = 1024, to = 65535, cidrs = var.database_subnet_cidrs },
  ]

  nacl_rules = {
    for item in flatten([
      for spec in local.nacl_rule_specs : [
        for idx, cidr in spec.cidrs : {
          key         = "${spec.tier}_${spec.egress ? "out" : "in"}_${spec.name}_${idx}"
          tier        = spec.tier
          egress      = spec.egress
          rule_number = spec.base_rule + idx
          protocol    = spec.protocol
          from_port   = spec.from
          to_port     = spec.to
          cidr_block  = cidr
        }
      ]
    ]) : item.key => item
  }
}
