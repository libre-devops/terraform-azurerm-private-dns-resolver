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

# Terraform Azure Private DNS Resolver

Azure DNS Private Resolver: resolver, inbound and outbound endpoints, forwarding rulesets,
rules, and vnet links, the hybrid DNS piece that keeps resolution working once anything goes
private-endpoint-only.

[![CI](https://github.com/libre-devops/terraform-azurerm-private-dns-resolver/actions/workflows/ci.yml/badge.svg)](https://github.com/libre-devops/terraform-azurerm-private-dns-resolver/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/libre-devops/terraform-azurerm-private-dns-resolver?sort=semver&label=release)](https://github.com/libre-devops/terraform-azurerm-private-dns-resolver/releases/latest)
[![Terraform Registry](https://img.shields.io/badge/registry-libre--devops-7B42BC?logo=terraform&logoColor=white)](https://registry.terraform.io/namespaces/libre-devops)
[![License](https://img.shields.io/github/license/libre-devops/terraform-azurerm-private-dns-resolver)](./LICENSE)

---

## Overview

The DNS Private Resolver is what lets on-premises networks resolve Azure privatelink zones
(inbound) and lets Azure conditionally forward corp domains back out (outbound), without
running DNS VMs. The module manages the whole six-resource family as typed maps, cross
referenced by key:

- **Resolvers** bind to a vnet (Azure allows exactly one per vnet); **inbound endpoints** give
  peered and on-premises networks an IP to query, on a dedicated subnet delegated to
  Microsoft.Network/dnsResolvers; **outbound endpoints** (their own delegated subnet) carry
  conditional forwarding out.
- **Forwarding rulesets** bind outbound endpoints, **rules** send FQDNs (trailing dot enforced
  at plan time, ARM refuses them otherwise) to target DNS servers, and a bare "." domain is the
  documented forward-everything wildcard, with its caveats spelled out on the variable: the
  target must also resolve public names, Azure-reserved domains bypass it, and it must never be
  used on a vnet carrying an ExpressRoute gateway. **Vnet links** make rules apply to spokes.
- **Cost is treated as a first-class concern**: endpoints bill hourly whether used or not, so
  check blocks surface rulesets that forward nothing and outbound endpoints nothing consumes,
  and this repo's CI destroy step runs unconditionally so even a failed apply cannot strand
  endpoints.
- **Composition-ready outputs**: ids and zipmaps per family, and inbound_endpoint_ips, the
  addresses on-premises conditional forwarders and DNS server settings point at.

The examples are runnable: `minimal` is a resolver with one inbound endpoint (the smallest
billable set); `complete` is the full family with a corp forwarding rule, the disabled "."
wildcard, and the ruleset linked back to its vnet.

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
| [azurerm_private_dns_resolver.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/private_dns_resolver) | resource |
| [azurerm_private_dns_resolver_dns_forwarding_ruleset.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/private_dns_resolver_dns_forwarding_ruleset) | resource |
| [azurerm_private_dns_resolver_forwarding_rule.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/private_dns_resolver_forwarding_rule) | resource |
| [azurerm_private_dns_resolver_inbound_endpoint.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/private_dns_resolver_inbound_endpoint) | resource |
| [azurerm_private_dns_resolver_outbound_endpoint.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/private_dns_resolver_outbound_endpoint) | resource |
| [azurerm_private_dns_resolver_virtual_network_link.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/private_dns_resolver_virtual_network_link) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_forwarding_rules"></a> [forwarding\_rules](#input\_forwarding\_rules) | Map of forwarding rules keyed by rule name (purpose form). Each rule sends queries for<br/>domain\_name (which ARM requires as an FQDN WITH the trailing dot, for example<br/>corp.contoso.com.) from a ruleset to one or more target DNS servers. A domain\_name of just<br/>"." is the wildcard: it forwards ALL domains, the force-tunnel posture that sends every<br/>query in linked vnets to the targets (more specific rules still win). Wildcard caveats per<br/>the docs: the target DNS service must be able to resolve PUBLIC names (Azure services<br/>depend on public resolution), a set of Azure-reserved domains bypasses the wildcard, and<br/>never wildcard a vnet that carries an ExpressRoute virtual network gateway (it breaks<br/>management connectivity). Reference an in-module ruleset by map key (ruleset) or an<br/>external one by id (ruleset\_id). | <pre>map(object({<br/>    ruleset    = optional(string)<br/>    ruleset_id = optional(string)<br/><br/>    domain_name = string<br/>    enabled     = optional(bool, true)<br/>    metadata    = optional(map(string), {})<br/><br/>    target_dns_servers = list(object({<br/>      ip_address = string<br/>      port       = optional(number, 53)<br/>    }))<br/>  }))</pre> | `{}` | no |
| <a name="input_forwarding_rulesets"></a> [forwarding\_rulesets](#input\_forwarding\_rulesets) | Map of DNS forwarding rulesets keyed by name (dnsfrs-...). A ruleset binds to one or more<br/>outbound endpoints and carries forwarding rules; vnet links attach it to the networks that<br/>should use those rules. Reference in-module outbound endpoints by map key<br/>(outbound\_endpoints) or external ones by id (outbound\_endpoint\_ids); at least one across<br/>both. | <pre>map(object({<br/>    outbound_endpoints    = optional(list(string), [])<br/>    outbound_endpoint_ids = optional(list(string), [])<br/>  }))</pre> | `{}` | no |
| <a name="input_inbound_endpoints"></a> [inbound\_endpoints](#input\_inbound\_endpoints) | Map of inbound endpoints keyed by name (in-...). An inbound endpoint gives on-premises and<br/>peered networks an IP inside the vnet to send DNS queries to. The subnet must be dedicated<br/>and delegated to Microsoft.Network/dnsResolvers. Reference an in-module resolver by map key<br/>(resolver) or an external one by id (resolver\_id). | <pre>map(object({<br/>    resolver    = optional(string)<br/>    resolver_id = optional(string)<br/><br/>    subnet_id                    = string<br/>    private_ip_allocation_method = optional(string, "Dynamic")<br/>  }))</pre> | `{}` | no |
| <a name="input_location"></a> [location](#input\_location) | Azure region for the resolver resources. | `string` | n/a | yes |
| <a name="input_outbound_endpoints"></a> [outbound\_endpoints](#input\_outbound\_endpoints) | Map of outbound endpoints keyed by name (out-...). An outbound endpoint is where conditional<br/>forwarding leaves the vnet; rulesets bind to it. The subnet must be dedicated and delegated<br/>to Microsoft.Network/dnsResolvers (a different subnet from the inbound endpoint). Reference<br/>an in-module resolver by map key (resolver) or an external one by id (resolver\_id). | <pre>map(object({<br/>    resolver    = optional(string)<br/>    resolver_id = optional(string)<br/><br/>    subnet_id = string<br/>  }))</pre> | `{}` | no |
| <a name="input_resolvers"></a> [resolvers](#input\_resolvers) | Map of DNS private resolvers keyed by name (dnspr-...). Azure allows ONE resolver per<br/>virtual network, and the resolver must live in the vnet's region. The vnet must NOT have<br/>virtual network encryption enabled: encrypted vnets do not support the resolver (nor<br/>Application Gateway or Azure Firewall), so leave the network module's<br/>encryption\_enforcement at its null default on resolver vnets. Endpoints reference their<br/>resolver by this map's keys. | <pre>map(object({<br/>    virtual_network_id = string<br/>  }))</pre> | `{}` | no |
| <a name="input_resource_group_id"></a> [resource\_group\_id](#input\_resource\_group\_id) | Id of the resource group to deploy into; the name is parsed from the id. | `string` | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags applied to all resources. | `map(string)` | `{}` | no |
| <a name="input_virtual_network_links"></a> [virtual\_network\_links](#input\_virtual\_network\_links) | Map of ruleset virtual network links keyed by link name (purpose form). A link makes a<br/>ruleset's forwarding rules apply to a vnet's DNS resolution; link every spoke that should<br/>follow the rules. Reference an in-module ruleset by map key (ruleset) or an external one by<br/>id (ruleset\_id). | <pre>map(object({<br/>    ruleset    = optional(string)<br/>    ruleset_id = optional(string)<br/><br/>    virtual_network_id = string<br/>    metadata           = optional(map(string), {})<br/>  }))</pre> | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_forwarding_rule_ids"></a> [forwarding\_rule\_ids](#output\_forwarding\_rule\_ids) | Map of forwarding rule name to its id. |
| <a name="output_forwarding_ruleset_ids"></a> [forwarding\_ruleset\_ids](#output\_forwarding\_ruleset\_ids) | Map of forwarding ruleset name to its id. |
| <a name="output_forwarding_ruleset_ids_zipmap"></a> [forwarding\_ruleset\_ids\_zipmap](#output\_forwarding\_ruleset\_ids\_zipmap) | Map of forwarding ruleset name to {name, id} for easy composition. |
| <a name="output_inbound_endpoint_ids"></a> [inbound\_endpoint\_ids](#output\_inbound\_endpoint\_ids) | Map of inbound endpoint name to its id. |
| <a name="output_inbound_endpoint_ips"></a> [inbound\_endpoint\_ips](#output\_inbound\_endpoint\_ips) | Map of inbound endpoint name to the private IP on-premises and peered networks send DNS queries to (the value DNS server settings and conditional forwarders point at). |
| <a name="output_outbound_endpoint_ids"></a> [outbound\_endpoint\_ids](#output\_outbound\_endpoint\_ids) | Map of outbound endpoint name to its id. |
| <a name="output_resolver_ids"></a> [resolver\_ids](#output\_resolver\_ids) | Map of resolver name to its id. |
| <a name="output_resolver_ids_zipmap"></a> [resolver\_ids\_zipmap](#output\_resolver\_ids\_zipmap) | Map of resolver name to {name, id} for easy composition. |
| <a name="output_virtual_network_link_ids"></a> [virtual\_network\_link\_ids](#output\_virtual\_network\_link\_ids) | Map of virtual network link name to its id. |
<!-- END_TF_DOCS -->
