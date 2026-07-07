output "inbound_endpoint_ips" {
  description = "Map of inbound endpoint name to the IP DNS queries are sent to."
  value       = module.private_dns_resolver.inbound_endpoint_ips
}

output "resolver_ids" {
  description = "Map of resolver name to id."
  value       = module.private_dns_resolver.resolver_ids
}
