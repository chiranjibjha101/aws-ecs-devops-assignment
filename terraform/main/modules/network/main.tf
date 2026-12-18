module "label" {
  source  = "cloudposse/label/null"
  version = "0.25.0"

  context    = var.context
  attributes = ["vpc"]
}

module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "6.9.0"

  name = module.label.id
  cidr = var.vpc_cidr

  azs              = var.azs
  public_subnets   = var.public_subnet_cidrs
  private_subnets  = var.private_subnet_cidrs
  database_subnets = var.database_subnet_cidrs

  create_database_subnet_group           = true
  create_database_subnet_route_table     = true
  create_database_internet_gateway_route = false
  create_database_nat_gateway_route      = false

  enable_dns_hostnames = true
  enable_dns_support   = true

  enable_nat_gateway     = var.enable_nat_gateway
  single_nat_gateway     = var.single_nat_gateway
  one_nat_gateway_per_az = var.enable_nat_gateway && !var.single_nat_gateway

  # Lock down default SG and default NACL; modules/security owns explicit rules.
  manage_default_security_group  = true
  default_security_group_ingress = []
  default_security_group_egress  = []

  manage_default_network_acl  = true
  default_network_acl_ingress = []
  default_network_acl_egress  = []

  public_dedicated_network_acl   = false
  private_dedicated_network_acl  = false
  database_dedicated_network_acl = false

  tags                 = module.label.tags
  public_subnet_tags   = { Tier = "public" }
  private_subnet_tags  = { Tier = "app" }
  database_subnet_tags = { Tier = "data" }
}

data "aws_region" "current" {}

# S3 Gateway endpoint keeps ECR layer pulls off the NAT Gateway at zero hourly cost.
resource "aws_vpc_endpoint" "s3" {
  vpc_id            = module.vpc.vpc_id
  service_name      = "com.amazonaws.${data.aws_region.current.region}.s3"
  vpc_endpoint_type = "Gateway"
  route_table_ids   = module.vpc.private_route_table_ids
  tags              = merge(module.label.tags, { Name = "${module.label.id}-s3-vpce" })

  depends_on = [module.vpc]
}
