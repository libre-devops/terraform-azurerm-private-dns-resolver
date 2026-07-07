output "forwarding_rule_ids" {
  description = "Map of forwarding rule name to id."
  value       = module.private_dns_resolver.forwarding_rule_ids
}

output "forwarding_ruleset_ids" {
  description = "Map of forwarding ruleset name to id."
  value       = module.private_dns_resolver.forwarding_ruleset_ids
}

output "inbound_endpoint_ips" {
  description = "Map of inbound endpoint name to the IP DNS queries are sent to."
  value       = module.private_dns_resolver.inbound_endpoint_ips
}

output "resolver_ids" {
  description = "Map of resolver name to id."
  value       = module.private_dns_resolver.resolver_ids
}

output "virtual_network_link_ids" {
  description = "Map of vnet link name to id."
  value       = module.private_dns_resolver.virtual_network_link_ids
}
