output "forwarding_rule_ids" {
  description = "Map of forwarding rule name to its id."
  value       = { for k, v in azurerm_private_dns_resolver_forwarding_rule.this : k => v.id }
}

output "forwarding_ruleset_ids" {
  description = "Map of forwarding ruleset name to its id."
  value       = { for k, v in azurerm_private_dns_resolver_dns_forwarding_ruleset.this : k => v.id }
}

output "forwarding_ruleset_ids_zipmap" {
  description = "Map of forwarding ruleset name to {name, id} for easy composition."
  value       = { for k, v in azurerm_private_dns_resolver_dns_forwarding_ruleset.this : k => { name = v.name, id = v.id } }
}

output "inbound_endpoint_ids" {
  description = "Map of inbound endpoint name to its id."
  value       = { for k, v in azurerm_private_dns_resolver_inbound_endpoint.this : k => v.id }
}

output "inbound_endpoint_ips" {
  description = "Map of inbound endpoint name to the private IP on-premises and peered networks send DNS queries to (the value DNS server settings and conditional forwarders point at)."
  value       = { for k, v in azurerm_private_dns_resolver_inbound_endpoint.this : k => v.ip_configurations[0].private_ip_address }
}

output "outbound_endpoint_ids" {
  description = "Map of outbound endpoint name to its id."
  value       = { for k, v in azurerm_private_dns_resolver_outbound_endpoint.this : k => v.id }
}

output "resolver_ids" {
  description = "Map of resolver name to its id."
  value       = { for k, v in azurerm_private_dns_resolver.this : k => v.id }
}

output "resolver_ids_zipmap" {
  description = "Map of resolver name to {name, id} for easy composition."
  value       = { for k, v in azurerm_private_dns_resolver.this : k => { name = v.name, id = v.id } }
}

output "virtual_network_link_ids" {
  description = "Map of virtual network link name to its id."
  value       = { for k, v in azurerm_private_dns_resolver_virtual_network_link.this : k => v.id }
}
