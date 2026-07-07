locals {
  rg_name = provider::azurerm::parse_resource_id(var.resource_group_id)["resource_group_name"]
}

resource "azurerm_private_link_service" "this" {
  for_each = var.private_link_services

  resource_group_name = local.rg_name
  location            = var.location
  tags                = var.tags

  name = each.key

  load_balancer_frontend_ip_configuration_ids = each.value.load_balancer_frontend_ip_configuration_ids

  auto_approval_subscription_ids = each.value.auto_approval_subscription_ids
  visibility_subscription_ids    = each.value.visibility_subscription_ids

  destination_ip_address = each.value.destination_ip_address
  fqdns                  = each.value.fqdns
  proxy_protocol_enabled = each.value.proxy_protocol_enabled

  dynamic "nat_ip_configuration" {
    for_each = each.value.nat_ip_configurations

    content {
      name                       = nat_ip_configuration.value.name
      subnet_id                  = nat_ip_configuration.value.subnet_id
      primary                    = nat_ip_configuration.value.primary
      private_ip_address         = nat_ip_configuration.value.private_ip_address
      private_ip_address_version = nat_ip_configuration.value.private_ip_address_version
    }
  }
}
