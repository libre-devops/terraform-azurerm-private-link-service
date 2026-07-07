output "aliases" {
  description = "Map of service name to its alias, the globally unique handle consumers in other tenants use to build a private endpoint to this service."
  value       = { for k, v in azurerm_private_link_service.this : k => v.alias }
}

output "ids" {
  description = "Map of service name to its id (a consumer private endpoint's private_connection_resource_id; no subresource names are needed for a PLS)."
  value       = { for k, v in azurerm_private_link_service.this : k => v.id }
}

output "ids_zipmap" {
  description = "Map of service name to {name, id} for easy composition."
  value       = { for k, v in azurerm_private_link_service.this : k => { name = v.name, id = v.id } }
}
