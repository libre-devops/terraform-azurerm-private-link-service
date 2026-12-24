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
