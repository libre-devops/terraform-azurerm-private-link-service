# Who can ask to connect to a private link service. In an HCP Terraform or Terraform Enterprise policy set
# this checks every azurerm_private_link_service in a plan, whichever module or resource block it comes from.
policy {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 5.0.0, < 6.0.0"
    }
  }
}

resource_policy "azurerm_private_link_service" "not_visible_to_everyone" {
  enforcement_level = "advisory"

  enforce {
    # Left out or empty, only people with an Azure role on the service can see it, which is tighter still.
    condition     = attrs.visibility_subscription_ids != null ? !core::contains(attrs.visibility_subscription_ids, "*") : true
    error_message = "List the consumers' subscription ids in visibility_subscription_ids and not *, so that a leaked alias is not enough to request a connection. Ignore this if the service is meant for the public."
  }
}
