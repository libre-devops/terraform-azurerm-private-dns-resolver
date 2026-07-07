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
