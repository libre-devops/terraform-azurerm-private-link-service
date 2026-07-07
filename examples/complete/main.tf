locals {
  location  = lookup(var.regions, var.loc, "uksouth")
  rg_name   = "rg-${var.short}-${var.loc}-${terraform.workspace}-002"
  vnet_name = "vnet-${var.short}-${var.loc}-${terraform.workspace}-002"
  lb_name   = "lbi-${var.short}-${var.loc}-${terraform.workspace}-002"
  pl_name   = "pl-${var.short}-${var.loc}-${terraform.workspace}-002"
}

data "azurerm_client_config" "current" {}

module "tags" {
  source  = "libre-devops/tags/azurerm"
  version = "~> 4.0"

  cost_centre     = "1888/67"
  owner           = "platform@example.com"
  deployed_branch = var.deployed_branch
  deployed_repo   = var.deployed_repo
  additional_tags = { Application = "terraform-azurerm-private-link-service" }
}

module "rg" {
  source  = "libre-devops/rg/azurerm"
  version = "~> 4.0"

  resource_groups = [{ name = local.rg_name, location = local.location, tags = module.tags.tags }]
}

# Three subnets: the LB frontend, the PLS NAT subnet (private link service policies OFF), and
# the consumer subnet the private endpoint lands in.
module "network" {
  source  = "libre-devops/network/azurerm"
  version = "~> 4.0"

  resource_group_id = module.rg.ids[local.rg_name]
  location          = local.location
  tags              = module.tags.tags

  vnet_name     = local.vnet_name
  address_space = ["10.101.0.0/24"]

  subnets = {
    "snet-app-${local.vnet_name}" = {
      address_prefixes = ["10.101.0.0/27"]
    }

    "snet-plsnat-${local.vnet_name}" = {
      address_prefixes                              = ["10.101.0.32/27"]
      private_link_service_network_policies_enabled = false
    }

    "snet-pep-${local.vnet_name}" = {
      address_prefixes = ["10.101.0.64/27"]
    }
  }
}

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

# Complete call: two NAT addresses (one primary), visibility restricted to this subscription
# with auto-approval for it (the subset rule is validated at plan time), and proxy protocol on
# so the backend can recover the consumer's source details.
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

      nat_ip_configurations = [
        {
          name      = "nat-primary"
          subnet_id = module.network.subnet_ids["snet-plsnat-${local.vnet_name}"]
          primary   = true
        },
        {
          name      = "nat-secondary"
          subnet_id = module.network.subnet_ids["snet-plsnat-${local.vnet_name}"]
        },
      ]

      visibility_subscription_ids    = [data.azurerm_client_config.current.subscription_id]
      auto_approval_subscription_ids = [data.azurerm_client_config.current.subscription_id]

      proxy_protocol_enabled = true
    }
  }
}

# The live proof: a consumer private endpoint onto our own service (no subresource names for a
# PLS). Auto-approval makes the connection complete without a manual step.
module "private_endpoint" {
  source  = "libre-devops/private-endpoint/azurerm"
  version = "~> 4.1"

  resource_group_id = module.rg.ids[local.rg_name]
  location          = local.location
  tags              = module.tags.tags

  private_endpoints = {
    consumer = {
      subnet_id = module.network.subnet_ids["snet-pep-${local.vnet_name}"]

      private_service_connection = {
        private_connection_resource_id = module.private_link_service.ids[local.pl_name]
        is_private_link_service        = true
      }
    }
  }
}
