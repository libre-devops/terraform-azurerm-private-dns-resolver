locals {
  rg_name = provider::azurerm::parse_resource_id(var.resource_group_id)["resource_group_name"]
}

resource "azurerm_private_dns_resolver" "this" {
  for_each = var.resolvers

  resource_group_name = local.rg_name
  location            = var.location
  tags                = var.tags

  name = each.key

  virtual_network_id = each.value.virtual_network_id
}

resource "azurerm_private_dns_resolver_inbound_endpoint" "this" {
  for_each = var.inbound_endpoints

  location = var.location
  tags     = var.tags

  name = each.key

  private_dns_resolver_id = (
    each.value.resolver != null
    ? azurerm_private_dns_resolver.this[each.value.resolver].id
    : each.value.resolver_id
  )

  # Exactly one ip_configuration is allowed; the subnet must be dedicated and delegated to
  # Microsoft.Network/dnsResolvers.
  ip_configurations {
    subnet_id                    = each.value.subnet_id
    private_ip_allocation_method = each.value.private_ip_allocation_method
  }
}

resource "azurerm_private_dns_resolver_outbound_endpoint" "this" {
  for_each = var.outbound_endpoints

  location = var.location
  tags     = var.tags

  name = each.key

  private_dns_resolver_id = (
    each.value.resolver != null
    ? azurerm_private_dns_resolver.this[each.value.resolver].id
    : each.value.resolver_id
  )

  subnet_id = each.value.subnet_id
}

resource "azurerm_private_dns_resolver_dns_forwarding_ruleset" "this" {
  for_each = var.forwarding_rulesets

  resource_group_name = local.rg_name
  location            = var.location
  tags                = var.tags

  name = each.key

  private_dns_resolver_outbound_endpoint_ids = concat(
    [for k in each.value.outbound_endpoints : azurerm_private_dns_resolver_outbound_endpoint.this[k].id],
    each.value.outbound_endpoint_ids,
  )
}

resource "azurerm_private_dns_resolver_forwarding_rule" "this" {
  for_each = var.forwarding_rules

  name = each.key

  dns_forwarding_ruleset_id = (
    each.value.ruleset != null
    ? azurerm_private_dns_resolver_dns_forwarding_ruleset.this[each.value.ruleset].id
    : each.value.ruleset_id
  )

  domain_name = each.value.domain_name
  enabled     = each.value.enabled
  metadata    = each.value.metadata

  dynamic "target_dns_servers" {
    for_each = each.value.target_dns_servers

    content {
      ip_address = target_dns_servers.value.ip_address
      port       = target_dns_servers.value.port
    }
  }
}

resource "azurerm_private_dns_resolver_virtual_network_link" "this" {
  for_each = var.virtual_network_links

  name = each.key

  dns_forwarding_ruleset_id = (
    each.value.ruleset != null
    ? azurerm_private_dns_resolver_dns_forwarding_ruleset.this[each.value.ruleset].id
    : each.value.ruleset_id
  )

  virtual_network_id = each.value.virtual_network_id
  metadata           = each.value.metadata
}
