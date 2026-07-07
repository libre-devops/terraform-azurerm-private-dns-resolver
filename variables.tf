variable "forwarding_rules" {
  description = <<-EOT
    Map of forwarding rules keyed by rule name (purpose form). Each rule sends queries for
    domain_name (which ARM requires as an FQDN WITH the trailing dot, for example
    corp.contoso.com.) from a ruleset to one or more target DNS servers. A domain_name of just
    "." is the wildcard: it forwards ALL domains, the force-tunnel posture that sends every
    query in linked vnets to the targets (more specific rules still win). Wildcard caveats per
    the docs: the target DNS service must be able to resolve PUBLIC names (Azure services
    depend on public resolution), a set of Azure-reserved domains bypasses the wildcard, and
    never wildcard a vnet that carries an ExpressRoute virtual network gateway (it breaks
    management connectivity). Reference an in-module ruleset by map key (ruleset) or an
    external one by id (ruleset_id).
  EOT
  type = map(object({
    ruleset    = optional(string)
    ruleset_id = optional(string)

    domain_name = string
    enabled     = optional(bool, true)
    metadata    = optional(map(string), {})

    target_dns_servers = list(object({
      ip_address = string
      port       = optional(number, 53)
    }))
  }))
  default = {}

  validation {
    condition = alltrue([
      for r in values(var.forwarding_rules) :
      length([for ref in [r.ruleset, r.ruleset_id] : ref if ref != null]) == 1
    ])
    error_message = "Each forwarding rule needs exactly one of ruleset (in-module key) or ruleset_id."
  }

  validation {
    condition = alltrue([
      for r in values(var.forwarding_rules) :
      r.ruleset == null || contains(keys(var.forwarding_rulesets), coalesce(r.ruleset, "-"))
    ])
    error_message = "ruleset must reference a key of forwarding_rulesets."
  }

  validation {
    condition     = alltrue([for r in values(var.forwarding_rules) : endswith(r.domain_name, ".")])
    error_message = "domain_name must be a fully qualified name ending with a trailing dot (corp.contoso.com.); ARM refuses it otherwise."
  }

  validation {
    condition = alltrue(flatten([
      for r in values(var.forwarding_rules) : [
        for t in r.target_dns_servers : t.port >= 1 && t.port <= 65535
      ]
    ]))
    error_message = "target_dns_servers port must be between 1 and 65535."
  }

  validation {
    condition     = alltrue([for r in values(var.forwarding_rules) : length(r.target_dns_servers) > 0])
    error_message = "Each forwarding rule needs at least one target DNS server."
  }
}

variable "forwarding_rulesets" {
  description = <<-EOT
    Map of DNS forwarding rulesets keyed by name (dnsfrs-...). A ruleset binds to one or more
    outbound endpoints and carries forwarding rules; vnet links attach it to the networks that
    should use those rules. Reference in-module outbound endpoints by map key
    (outbound_endpoints) or external ones by id (outbound_endpoint_ids); at least one across
    both.
  EOT
  type = map(object({
    outbound_endpoints    = optional(list(string), [])
    outbound_endpoint_ids = optional(list(string), [])
  }))
  default = {}

  validation {
    condition = alltrue([
      for rs in values(var.forwarding_rulesets) :
      length(rs.outbound_endpoints) + length(rs.outbound_endpoint_ids) > 0
    ])
    error_message = "Each ruleset needs at least one outbound endpoint (in-module key or external id)."
  }

  validation {
    condition = alltrue(flatten([
      for rs in values(var.forwarding_rulesets) : [
        for k in rs.outbound_endpoints : contains(keys(var.outbound_endpoints), k)
      ]
    ]))
    error_message = "outbound_endpoints entries must reference keys of outbound_endpoints."
  }
}

variable "inbound_endpoints" {
  description = <<-EOT
    Map of inbound endpoints keyed by name (in-...). An inbound endpoint gives on-premises and
    peered networks an IP inside the vnet to send DNS queries to. The subnet must be dedicated
    and delegated to Microsoft.Network/dnsResolvers. Reference an in-module resolver by map key
    (resolver) or an external one by id (resolver_id).
  EOT
  type = map(object({
    resolver    = optional(string)
    resolver_id = optional(string)

    subnet_id                    = string
    private_ip_allocation_method = optional(string, "Dynamic")
  }))
  default = {}

  validation {
    condition = alltrue([
      for e in values(var.inbound_endpoints) :
      length([for ref in [e.resolver, e.resolver_id] : ref if ref != null]) == 1
    ])
    error_message = "Each inbound endpoint needs exactly one of resolver (in-module key) or resolver_id."
  }

  validation {
    condition = alltrue([
      for e in values(var.inbound_endpoints) :
      e.resolver == null || contains(keys(var.resolvers), coalesce(e.resolver, "-"))
    ])
    error_message = "resolver must reference a key of resolvers."
  }

  validation {
    condition     = alltrue([for e in values(var.inbound_endpoints) : contains(["Dynamic", "Static"], e.private_ip_allocation_method)])
    error_message = "private_ip_allocation_method must be Dynamic or Static."
  }
}

variable "location" {
  description = "Azure region for the resolver resources."
  type        = string
}

variable "outbound_endpoints" {
  description = <<-EOT
    Map of outbound endpoints keyed by name (out-...). An outbound endpoint is where conditional
    forwarding leaves the vnet; rulesets bind to it. The subnet must be dedicated and delegated
    to Microsoft.Network/dnsResolvers (a different subnet from the inbound endpoint). Reference
    an in-module resolver by map key (resolver) or an external one by id (resolver_id).
  EOT
  type = map(object({
    resolver    = optional(string)
    resolver_id = optional(string)

    subnet_id = string
  }))
  default = {}

  validation {
    condition = alltrue([
      for e in values(var.outbound_endpoints) :
      length([for ref in [e.resolver, e.resolver_id] : ref if ref != null]) == 1
    ])
    error_message = "Each outbound endpoint needs exactly one of resolver (in-module key) or resolver_id."
  }

  validation {
    condition = alltrue([
      for e in values(var.outbound_endpoints) :
      e.resolver == null || contains(keys(var.resolvers), coalesce(e.resolver, "-"))
    ])
    error_message = "resolver must reference a key of resolvers."
  }
}

variable "resolvers" {
  description = <<-EOT
    Map of DNS private resolvers keyed by name (dnspr-...). Azure allows ONE resolver per
    virtual network, and the resolver must live in the vnet's region. The vnet must NOT have
    virtual network encryption enabled: encrypted vnets do not support the resolver (nor
    Application Gateway or Azure Firewall), so leave the network module's
    encryption_enforcement at its null default on resolver vnets. Endpoints reference their
    resolver by this map's keys.
  EOT
  type = map(object({
    virtual_network_id = string
  }))
  default = {}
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

variable "virtual_network_links" {
  description = <<-EOT
    Map of ruleset virtual network links keyed by link name (purpose form). A link makes a
    ruleset's forwarding rules apply to a vnet's DNS resolution; link every spoke that should
    follow the rules. Reference an in-module ruleset by map key (ruleset) or an external one by
    id (ruleset_id).
  EOT
  type = map(object({
    ruleset    = optional(string)
    ruleset_id = optional(string)

    virtual_network_id = string
    metadata           = optional(map(string), {})
  }))
  default = {}

  validation {
    condition = alltrue([
      for l in values(var.virtual_network_links) :
      length([for ref in [l.ruleset, l.ruleset_id] : ref if ref != null]) == 1
    ])
    error_message = "Each virtual network link needs exactly one of ruleset (in-module key) or ruleset_id."
  }

  validation {
    condition = alltrue([
      for l in values(var.virtual_network_links) :
      l.ruleset == null || contains(keys(var.forwarding_rulesets), coalesce(l.ruleset, "-"))
    ])
    error_message = "ruleset must reference a key of forwarding_rulesets."
  }
}
