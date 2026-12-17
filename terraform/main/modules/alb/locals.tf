module "alb_label" {
  source  = "cloudposse/label/null"
  version = "0.25.0"

  context         = var.context
  attributes      = ["alb"]
  id_length_limit = 32
}

module "tg_label" {
  source  = "cloudposse/label/null"
  version = "0.25.0"

  context         = var.context
  attributes      = ["tg"]
  id_length_limit = 32
}
