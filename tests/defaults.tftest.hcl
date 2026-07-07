# Plan-time tests for the module. The azurerm provider is mocked, so no credentials, no
# features block, and no cloud calls are needed:
#   terraform init -backend=false && terraform test

mock_provider "azurerm" {}

variables {
  resource_group_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-pls-01"
  location          = "uksouth"
  tags              = { Environment = "tst" }

  private_link_services = {
    "pl-ldo-uks-tst-001" = {
      load_balancer_frontend_ip_configuration_ids = [
        "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-pls-01/providers/Microsoft.Network/loadBalancers/lbi-ldo-uks-tst-001/frontendIPConfigurations/internal"
      ]

      nat_ip_configurations = [
        {
          name      = "nat-primary"
          subnet_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-pls-01/providers/Microsoft.Network/virtualNetworks/vnet-ldo-uks-tst-001/subnets/snet-plsnat"
          primary   = true
        },
      ]

      visibility_subscription_ids    = ["00000000-0000-0000-0000-000000000000"]
      auto_approval_subscription_ids = ["00000000-0000-0000-0000-000000000000"]
    }
  }
}

run "renders_the_service" {
  command = plan

  assert {
    condition     = length(azurerm_private_link_service.this) == 1
    error_message = "One private link service should plan."
  }

  assert {
    condition     = azurerm_private_link_service.this["pl-ldo-uks-tst-001"].nat_ip_configuration[0].primary == true
    error_message = "The primary NAT configuration should render."
  }

  assert {
    condition     = azurerm_private_link_service.this["pl-ldo-uks-tst-001"].proxy_protocol_enabled == false
    error_message = "Proxy protocol should default off."
  }

  assert {
    condition     = azurerm_private_link_service.this["pl-ldo-uks-tst-001"].resource_group_name == "rg-ldo-uks-tst-pls-01"
    error_message = "The resource group should parse from the id."
  }
}

run "warns_on_unrestricted_visibility" {
  command = plan

  variables {
    private_link_services = {
      "pl-ldo-uks-tst-001" = {
        load_balancer_frontend_ip_configuration_ids = [
          "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg/providers/Microsoft.Network/loadBalancers/lbi-x/frontendIPConfigurations/internal"
        ]

        nat_ip_configurations = [{
          name      = "nat-primary"
          subnet_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg/providers/Microsoft.Network/virtualNetworks/vnet-x/subnets/snet-x"
          primary   = true
        }]
      }
    }
  }

  expect_failures = [check.unrestricted_visibility_is_visible]
}

run "rejects_no_primary_nat" {
  command = plan

  variables {
    private_link_services = {
      "pl-bad" = {
        load_balancer_frontend_ip_configuration_ids = ["/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg/providers/Microsoft.Network/loadBalancers/lbi-x/frontendIPConfigurations/internal"]

        nat_ip_configurations = [{
          name      = "nat-one"
          subnet_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg/providers/Microsoft.Network/virtualNetworks/vnet-x/subnets/snet-x"
        }]
      }
    }
  }

  expect_failures = [var.private_link_services]
}

run "rejects_two_primary_nats" {
  command = plan

  variables {
    private_link_services = {
      "pl-bad" = {
        load_balancer_frontend_ip_configuration_ids = ["/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg/providers/Microsoft.Network/loadBalancers/lbi-x/frontendIPConfigurations/internal"]

        nat_ip_configurations = [
          {
            name      = "nat-one"
            subnet_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg/providers/Microsoft.Network/virtualNetworks/vnet-x/subnets/snet-x"
            primary   = true
          },
          {
            name      = "nat-two"
            subnet_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg/providers/Microsoft.Network/virtualNetworks/vnet-x/subnets/snet-x"
            primary   = true
          },
        ]
      }
    }
  }

  expect_failures = [var.private_link_services]
}

run "rejects_no_frontend_ids" {
  command = plan

  variables {
    private_link_services = {
      "pl-bad" = {
        load_balancer_frontend_ip_configuration_ids = []

        nat_ip_configurations = [{
          name      = "nat-primary"
          subnet_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg/providers/Microsoft.Network/virtualNetworks/vnet-x/subnets/snet-x"
          primary   = true
        }]
      }
    }
  }

  expect_failures = [var.private_link_services]
}

run "rejects_auto_approval_outside_visibility" {
  command = plan

  variables {
    private_link_services = {
      "pl-bad" = {
        load_balancer_frontend_ip_configuration_ids = ["/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg/providers/Microsoft.Network/loadBalancers/lbi-x/frontendIPConfigurations/internal"]

        nat_ip_configurations = [{
          name      = "nat-primary"
          subnet_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg/providers/Microsoft.Network/virtualNetworks/vnet-x/subnets/snet-x"
          primary   = true
        }]

        visibility_subscription_ids    = ["11111111-1111-1111-1111-111111111111"]
        auto_approval_subscription_ids = ["22222222-2222-2222-2222-222222222222"]
      }
    }
  }

  expect_failures = [var.private_link_services]
}
