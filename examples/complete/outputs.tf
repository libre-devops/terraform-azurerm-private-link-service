output "aliases" {
  description = "Map of service name to its consumer-facing alias."
  value       = module.private_link_service.aliases
}

output "ids" {
  description = "Map of service name to id."
  value       = module.private_link_service.ids
}
