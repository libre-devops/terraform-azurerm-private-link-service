variable "location" {
  description = "Azure region for the private link services."
  type        = string
}

variable "private_link_services" {
  description = <<-EOT
    Map of private link services keyed by name (pl-...). A PLS exposes whatever sits behind a
    STANDARD internal load balancer to consumer private endpoints:
    load_balancer_frontend_ip_configuration_ids takes the private-lb module's frontend ids per
    the pass-ids principle. nat_ip_configurations (one to eight) are the source NAT addresses
    consumer traffic arrives from, on a subnet with private_link_service_network_policies
    disabled; exactly one is primary. visibility_subscription_ids controls who can DISCOVER the
    service, auto_approval_subscription_ids who connects without manual approval; auto-approval
    must be a subset of visibility, validated here because ARM only rejects it at apply time.
    The computed alias output is the cross-tenant sharing handle.
  EOT
  type = map(object({
    load_balancer_frontend_ip_configuration_ids = list(string)

    nat_ip_configurations = list(object({
      name                       = string
      subnet_id                  = string
      primary                    = optional(bool, false)
      private_ip_address         = optional(string)
      private_ip_address_version = optional(string, "IPv4")
    }))

    auto_approval_subscription_ids = optional(list(string), [])
    visibility_subscription_ids    = optional(list(string), [])

    destination_ip_address = optional(string)
    fqdns                  = optional(list(string), [])
    proxy_protocol_enabled = optional(bool, false)
  }))
  default = {}

  validation {
    condition = alltrue([
      for s in values(var.private_link_services) :
      length(s.nat_ip_configurations) >= 1 && length(s.nat_ip_configurations) <= 8
    ])
    error_message = "Each private link service needs between one and eight nat_ip_configurations."
  }

  validation {
    condition = alltrue([
      for s in values(var.private_link_services) :
      length([for n in s.nat_ip_configurations : n if n.primary]) == 1
    ])
    error_message = "Exactly one nat_ip_configuration per service must have primary = true."
  }

  validation {
    condition = alltrue([
      for s in values(var.private_link_services) :
      length(s.load_balancer_frontend_ip_configuration_ids) > 0
    ])
    error_message = "Each private link service needs at least one load balancer frontend ip configuration id."
  }

  validation {
    condition = alltrue(flatten([
      for s in values(var.private_link_services) : [
        for n in s.nat_ip_configurations : contains(["IPv4", "IPv6"], n.private_ip_address_version)
      ]
    ]))
    error_message = "private_ip_address_version must be IPv4 or IPv6."
  }

  validation {
    condition = alltrue([
      for s in values(var.private_link_services) :
      length(s.visibility_subscription_ids) == 0 || alltrue([
        for sub in s.auto_approval_subscription_ids : contains(s.visibility_subscription_ids, sub)
      ])
    ])
    error_message = "auto_approval_subscription_ids must be a subset of visibility_subscription_ids when visibility is restricted; ARM only rejects the mismatch at apply time."
  }
}

variable "resource_group_id" {
  description = "Id of the resource group to deploy into; the name is parsed from the id."
  type        = string
}

variable "tags" {
  description = "Tags applied to all resources."
  type        = map(string)
  default     = {}
}
