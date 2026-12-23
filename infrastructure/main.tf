data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

# === VPN Servers ===

module "vpn_server" {
  source   = "./modules/vpn-server"
  for_each = var.vpn_locations

  name          = "${local.name_prefix}-${each.key}"
  region        = each.value.region
  instance_type = each.value.instance_type
  user_data     = file("${path.module}/scripts/wireguard-setup.sh")
}
