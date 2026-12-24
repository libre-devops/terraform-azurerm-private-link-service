<!--
  Keep the title and badges OUTSIDE the centered <div>: the Terraform Registry's markdown renderer
  does not parse markdown inside an HTML block, so a # heading or [![badge]] in the div renders as
  literal text on the registry. Only the logo (HTML) goes in the div.
-->
<div align="center">
  <a href="https://libredevops.org">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://libredevops.org/assets/libre-devops-white.png">
      <img alt="Libre DevOps" src="https://libredevops.org/assets/libre-devops-black.png" width="300">
    </picture>
  </a>
</div>

# Terraform Azure Private Link Service

Azure Private Link Services: expose whatever sits behind a standard internal load balancer to
consumer private endpoints, in your tenant or anyone's.

[![CI](https://github.com/libre-devops/terraform-azurerm-private-link-service/actions/workflows/ci.yml/badge.svg)](https://github.com/libre-devops/terraform-azurerm-private-link-service/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/libre-devops/terraform-azurerm-private-link-service?sort=semver&label=release)](https://github.com/libre-devops/terraform-azurerm-private-link-service/releases/latest)
[![Terraform Registry](https://img.shields.io/badge/registry-libre--devops-7B42BC?logo=terraform&logoColor=white)](https://registry.terraform.io/namespaces/libre-devops)
[![License](https://img.shields.io/github/license/libre-devops/terraform-azurerm-private-link-service)](./LICENSE)

---

## Overview

A Private Link Service is how you become the provider side of private link: consumers reach
your service through their own private endpoints, no peering, no public exposure, across
tenants if you let them. The module holds the sharp edges:

- **Composes private-lb**: `load_balancer_frontend_ip_configuration_ids` takes the frontend
  ids the private-lb module exports, per the pass-ids principle. The NAT subnet needs
  `private_link_service_network_policies_enabled = false` (the network module carries the
  flag) and one to eight NAT configurations with exactly one primary, validated.
- **The approval model is explicit**: `visibility_subscription_ids` controls who can discover
  the service, `auto_approval_subscription_ids` who connects without a manual approval, and
  the subset rule between them is validated at plan time because ARM only rejects the mismatch
  at apply. A check surfaces services left discoverable by every Azure subscription.
- **The `aliases` output** is the globally unique handle cross-tenant consumers use;
  `proxy_protocol_enabled` lets backends recover the consumer's source details.
- **The complete example is its own consumer**: a private endpoint back onto the service
  (`is_private_link_service = true` on the private-endpoint module, which has no subresource
  names for a PLS), auto-approved, applied and destroyed live.

Consumer-side composition uses the private-endpoint module 5.0.0 or later on azurerm 5 (PLS
targets are first-class there since 4.1.0).

## Terraform policy

[`policies`](./policies) holds [Terraform policies](https://developer.hashicorp.com/terraform/policy) for
the resources this module manages. In an HCP Terraform or Terraform Enterprise policy set they check
every plan, whichever module or resource block a resource comes from.

| Policy | Resource | What it asks for |
|--------|----------|------------------|
| `not_visible_to_everyone` | `azurerm_private_link_service` | List the consumers' subscription ids in `visibility_subscription_ids` and not *, so that a leaked alias is not enough to request a connection. Ignore this if the service is meant for the public. |

They warn and never stop a run, and the module works the same without them. To use them, copy the
folder at a release tag into the repository behind your policy set, and raise `enforcement_level` on
the ones that should stop a run. They need Terraform 1.17 or later. `just policy` checks them with
[`tfpolicy`](https://developer.hashicorp.com/terraform/policy/install), and the
[Terraform policy standards](https://libredevops.org/docs/documents/terraform-policy-standards) say how
they are written.

<!-- BEGIN_TF_DOCS -->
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

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [azurerm_private_link_service.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/private_link_service) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_location"></a> [location](#input\_location) | Azure region for the private link services. | `string` | n/a | yes |
| <a name="input_private_link_services"></a> [private\_link\_services](#input\_private\_link\_services) | Map of private link services keyed by name (pl-...). A PLS exposes whatever sits behind a<br/>STANDARD internal load balancer to consumer private endpoints:<br/>load\_balancer\_frontend\_ip\_configuration\_ids takes the private-lb module's frontend ids per<br/>the pass-ids principle. nat\_ip\_configurations (one to eight) are the source NAT addresses<br/>consumer traffic arrives from, on a subnet with private\_link\_service\_network\_policies<br/>disabled; exactly one is primary. visibility\_subscription\_ids controls who can DISCOVER the<br/>service, auto\_approval\_subscription\_ids who connects without manual approval; auto-approval<br/>must be a subset of visibility, validated here because ARM only rejects it at apply time.<br/>The computed alias output is the cross-tenant sharing handle. | <pre>map(object({<br/>    load_balancer_frontend_ip_configuration_ids = list(string)<br/><br/>    nat_ip_configurations = list(object({<br/>      name                       = string<br/>      subnet_id                  = string<br/>      primary                    = optional(bool, false)<br/>      private_ip_address         = optional(string)<br/>      private_ip_address_version = optional(string, "IPv4")<br/>    }))<br/><br/>    auto_approval_subscription_ids = optional(list(string), [])<br/>    visibility_subscription_ids    = optional(list(string), [])<br/><br/>    destination_ip_address = optional(string)<br/>    fqdns                  = optional(list(string), [])<br/>    proxy_protocol_enabled = optional(bool, false)<br/>  }))</pre> | `{}` | no |
| <a name="input_resource_group_id"></a> [resource\_group\_id](#input\_resource\_group\_id) | Id of the resource group to deploy into; the name is parsed from the id. | `string` | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags applied to all resources. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_aliases"></a> [aliases](#output\_aliases) | Map of service name to its alias, the globally unique handle consumers in other tenants use to build a private endpoint to this service. |
| <a name="output_ids"></a> [ids](#output\_ids) | Map of service name to its id (a consumer private endpoint's private\_connection\_resource\_id; no subresource names are needed for a PLS). |
| <a name="output_ids_zipmap"></a> [ids\_zipmap](#output\_ids\_zipmap) | Map of service name to {name, id} for easy composition. |
<!-- END_TF_DOCS -->
