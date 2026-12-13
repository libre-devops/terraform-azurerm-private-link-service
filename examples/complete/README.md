<!--
  Header for the complete example README. Edit this file, then run `just docs`
  (or ./Sort-LdoTerraform.ps1 -IncludeExamples) to regenerate the section between the markers.
  The example's main.tf is embedded into the README automatically (see .terraform-docs.yml).
-->
<div align="center">
  <a href="https://libredevops.org">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://libredevops.org/assets/libre-devops-white.png">
      <img alt="Libre DevOps" src="https://libredevops.org/assets/libre-devops-black.png" width="200">
    </picture>
  </a>
</div>

# Complete example

Exercises the full surface: two NAT addresses, visibility and auto-approval restricted to the
running subscription, proxy protocol on, and the live proof of the whole point, a consumer
private endpoint back onto our own service, auto-approved. The environment comes from the Terraform workspace
(`terraform.workspace`), not a variable. Run it with `just e2e complete`, which applies the stack
then always destroys it.

[![Terraform Registry](https://img.shields.io/badge/registry-libre--devops-7B42BC?logo=terraform&logoColor=white)](https://registry.terraform.io/namespaces/libre-devops)

<!-- BEGIN_TF_DOCS -->
## Example configuration

```hcl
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
  version = "~> 5.0"

  resource_groups = [{ name = local.rg_name, location = local.location, tags = module.tags.tags }]
}

# Three subnets: the LB frontend, the PLS NAT subnet (private link service policies OFF), and
# the consumer subnet the private endpoint lands in.
module "network" {
  source  = "libre-devops/network/azurerm"
  version = "~> 5.0"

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
  version = "~> 5.0"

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
  version = "~> 5.0"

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
```

## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.17.0, < 2.0.0 |
| <a name="requirement_azurerm"></a> [azurerm](#requirement\_azurerm) | >= 5.0.0, < 6.0.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_azurerm"></a> [azurerm](#provider\_azurerm) | >= 5.0.0, < 6.0.0 |

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| <a name="module_network"></a> [network](#module\_network) | libre-devops/network/azurerm | ~> 5.0 |
| <a name="module_private_endpoint"></a> [private\_endpoint](#module\_private\_endpoint) | libre-devops/private-endpoint/azurerm | ~> 5.0 |
| <a name="module_private_lb"></a> [private\_lb](#module\_private\_lb) | libre-devops/private-lb/azurerm | ~> 5.0 |
| <a name="module_private_link_service"></a> [private\_link\_service](#module\_private\_link\_service) | ../../ | n/a |
| <a name="module_rg"></a> [rg](#module\_rg) | libre-devops/rg/azurerm | ~> 5.0 |
| <a name="module_tags"></a> [tags](#module\_tags) | libre-devops/tags/azurerm | ~> 4.0 |

## Resources

| Name | Type |
| ---- | ---- |
| [azurerm_client_config.current](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/data-sources/client_config) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_deployed_branch"></a> [deployed\_branch](#input\_deployed\_branch) | Git branch the deployment came from. Auto-filled in CI from TF\_VAR\_deployed\_branch. | `string` | `""` | no |
| <a name="input_deployed_repo"></a> [deployed\_repo](#input\_deployed\_repo) | Repository URL the deployment came from. Auto-filled in CI from TF\_VAR\_deployed\_repo. | `string` | `""` | no |
| <a name="input_loc"></a> [loc](#input\_loc) | Outfix: short Azure region code used in resource names (for example uks). | `string` | `"uks"` | no |
| <a name="input_regions"></a> [regions](#input\_regions) | Map of short region codes to Azure region slugs. | `map(string)` | <pre>{<br/>  "eus": "eastus",<br/>  "euw": "westeurope",<br/>  "uks": "uksouth",<br/>  "ukw": "ukwest"<br/>}</pre> | no |
| <a name="input_short"></a> [short](#input\_short) | Infix: short product code used in resource names. | `string` | `"ldo"` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_aliases"></a> [aliases](#output\_aliases) | Map of service name to its consumer-facing alias. |
| <a name="output_ids"></a> [ids](#output\_ids) | Map of service name to id. |
<!-- END_TF_DOCS -->
