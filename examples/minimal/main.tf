locals {
  location  = lookup(var.regions, var.loc, "uksouth")
  rg_name   = "rg-${var.short}-${var.loc}-${terraform.workspace}-001"
  vnet_name = "vnet-${var.short}-${var.loc}-${terraform.workspace}-001"
  lb_name   = "lbi-${var.short}-${var.loc}-${terraform.workspace}-001"
  pl_name   = "pl-${var.short}-${var.loc}-${terraform.workspace}-001"
}

module "tags" {
  source  = "libre-devops/tags/azurerm"
  version = "~> 4.0"

  cost_centre     = "1888/67"
  owner           = "platform@example.com"
  deployed_branch = var.deployed_branch
  deployed_repo   = var.deployed_repo
}

module "rg" {
  source  = "libre-devops/rg/azurerm"
  version = "~> 4.0"

  resource_groups = [{ name = local.rg_name, location = local.location, tags = module.tags.tags }]
}

# The NAT subnet must have private link service network policies DISABLED; the frontend subnet
# is a plain one.
module "network" {
  source  = "libre-devops/network/azurerm"
  version = "~> 4.0"

  resource_group_id = module.rg.ids[local.rg_name]
  location          = local.location
  tags              = module.tags.tags

  vnet_name     = local.vnet_name
  address_space = ["10.100.0.0/24"]

  subnets = {
    "snet-app-${local.vnet_name}" = {
      address_prefixes = ["10.100.0.0/27"]
    }

    "snet-plsnat-${local.vnet_name}" = {
      address_prefixes                              = ["10.100.0.32/27"]
      private_link_service_network_policies_enabled = false
    }
  }
}

# The PLS fronts a STANDARD internal load balancer.
module "private_lb" {
  source  = "libre-devops/private-lb/azurerm"
  version = "~> 4.0"

  resource_group_id = module.rg.ids[local.rg_name]
  location          = local.location
  tags              = module.tags.tags

  lbs = {
    (local.lb_name) = {
      frontend_ip_configurations = {
        "internal" = { subnet_id = module.network.subnet_ids["snet-app-${local.vnet_name}"] }
      }

      backend_pools = { "app" = {} }

      probes = {
        "tcp-8080" = { port = 8080 }
      }

      rules = {
        "app-8080" = {
          frontend_port     = 80
          backend_port      = 8080
          backend_pool_keys = ["app"]
          probe_key         = "tcp-8080"
        }
      }
    }
  }
}

# Minimal call: one service on the load balancer frontend with a single primary NAT address.
module "private_link_service" {
  source = "../../"

  resource_group_id = module.rg.ids[local.rg_name]
  location          = local.location
  tags              = module.tags.tags

  private_link_services = {
    (local.pl_name) = {
      load_balancer_frontend_ip_configuration_ids = [
        module.private_lb.frontend_ip_configurations[local.lb_name][0].id
      ]

      nat_ip_configurations = [{
        name      = "nat-primary"
        subnet_id = module.network.subnet_ids["snet-plsnat-${local.vnet_name}"]
        primary   = true
      }]
    }
  }
}
