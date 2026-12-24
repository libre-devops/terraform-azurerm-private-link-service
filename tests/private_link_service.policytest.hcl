policytest {
  targets = ["private_link_service.policy.hcl"]
}

# What the module builds when only the required inputs are given.
resource "azurerm_private_link_service" "module_defaults" {
  attrs = {
    visibility_subscription_ids = []
  }
}

resource "azurerm_private_link_service" "one_subscription" {
  attrs = {
    visibility_subscription_ids = ["00000000-0000-0000-0000-000000000000"]
  }
}

resource "azurerm_private_link_service" "visibility_left_out" {
  attrs = {
    visibility_subscription_ids = null
  }
}

resource "azurerm_private_link_service" "anyone_with_the_alias" {
  expect_failure = true
  attrs = {
    visibility_subscription_ids = ["*"]
  }
}
