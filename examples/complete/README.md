<!--
  Header for the complete example README. Edit this file, then run `just docs`
  (or ./Sort-LdoTerraform.ps1 -IncludeExamples) to regenerate the section between the markers.
  The example's main.tf is embedded into the README automatically (see .terraform-docs.yml).
-->
<div align="center">
  <a href="https://libredevops.org">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://libredevops.org/assets/libre-devops-white.png">
      <img alt="Libre DevOps" src="https://libredevops.org/assets/libre-devops-black.png" width="200">
    </picture>
  </a>
</div>

# Complete example

Exercises the full six-resource family: inbound and outbound endpoints on their own delegated
subnets, a forwarding ruleset, a corp conditional forwarding rule plus the documented "."
force-tunnel wildcard (shipped disabled), and the ruleset linked back to the vnet. The environment comes from the Terraform workspace
(`terraform.workspace`), not a variable. Run it with `just e2e complete`, which applies the stack
then always destroys it.

[![Terraform Registry](https://img.shields.io/badge/registry-libre--devops-7B42BC?logo=terraform&logoColor=white)](https://registry.terraform.io/namespaces/libre-devops)

<!-- BEGIN_TF_DOCS -->
## Example configuration

```hcl
locals {
  location   = lookup(var.regions, var.loc, "uksouth")
  rg_name    = "rg-${var.short}-${var.loc}-${terraform.workspace}-002"
  vnet_name  = "vnet-${var.short}-${var.loc}-${terraform.workspace}-002"
  dnspr_name = "dnspr-${var.short}-${var.loc}-${terraform.workspace}-002"
  frs_name   = "dnsfrs-${var.short}-${var.loc}-${terraform.workspace}-002"
}

module "tags" {
  source  = "libre-devops/tags/azurerm"
  version = "~> 4.0"

  cost_centre     = "1888/67"
  owner           = "platform@example.com"
  deployed_branch = var.deployed_branch
  deployed_repo   = var.deployed_repo
  additional_tags = { Application = "terraform-azurerm-private-dns-resolver" }
}

module "rg" {
  source  = "libre-devops/rg/azurerm"
  version = "~> 5.0"

  resource_groups = [{ name = local.rg_name, location = local.location, tags = module.tags.tags }]
}

# Inbound and outbound endpoints each need their OWN dedicated subnet delegated to
# Microsoft.Network/dnsResolvers.
module "network" {
  source  = "libre-devops/network/azurerm"
  version = "~> 5.0"

  resource_group_id = module.rg.ids[local.rg_name]
  location          = local.location
  tags              = module.tags.tags

  vnet_name     = local.vnet_name
  address_space = ["10.81.0.0/24"]

  subnets = {
    "snet-dnsin-${local.vnet_name}" = {
      address_prefixes = ["10.81.0.0/28"]
      delegations      = ["Microsoft.Network/dnsResolvers"]
    }

    "snet-dnsout-${local.vnet_name}" = {
      address_prefixes = ["10.81.0.16/28"]
      delegations      = ["Microsoft.Network/dnsResolvers"]
    }
  }
}

# Complete call: the full six-resource family. Inbound for hybrid resolution INTO Azure,
# outbound plus a ruleset for conditional forwarding OUT, a corp-domain rule, the documented
# "." wildcard (safe here: only this example's empty vnet is linked), and the ruleset linked
# back to the vnet.
module "private_dns_resolver" {
  source = "../../"

  resource_group_id = module.rg.ids[local.rg_name]
  location          = local.location
  tags              = module.tags.tags

  resolvers = {
    (local.dnspr_name) = {
      virtual_network_id = module.network.vnet_id
    }
  }

  inbound_endpoints = {
    "in-${var.short}-${var.loc}-${terraform.workspace}-002" = {
      resolver  = local.dnspr_name
      subnet_id = module.network.subnet_ids["snet-dnsin-${local.vnet_name}"]
    }
  }

  outbound_endpoints = {
    "out-${var.short}-${var.loc}-${terraform.workspace}-002" = {
      resolver  = local.dnspr_name
      subnet_id = module.network.subnet_ids["snet-dnsout-${local.vnet_name}"]
    }
  }

  forwarding_rulesets = {
    (local.frs_name) = {
      outbound_endpoints = ["out-${var.short}-${var.loc}-${terraform.workspace}-002"]
    }
  }

  forwarding_rules = {
    # Conditional forwarding: corp names go to on-premises DNS (documentation addresses here).
    "rule-corp-to-onprem" = {
      ruleset     = local.frs_name
      domain_name = "corp.example.internal."

      target_dns_servers = [
        { ip_address = "192.0.2.53" },
        { ip_address = "192.0.2.54", port = 53 },
      ]

      metadata = { purpose = "hybrid-corp-resolution" }
    }

    # The "." wildcard forwards EVERYTHING (force-tunnel DNS). Shipped disabled: enabling it
    # sends every query in linked vnets to the target, which must then also resolve public
    # names, and it must never be used on a vnet with an ExpressRoute gateway.
    "rule-force-tunnel-all" = {
      ruleset     = local.frs_name
      domain_name = "."
      enabled     = false

      target_dns_servers = [
        { ip_address = "192.0.2.53" },
      ]
    }
  }

  virtual_network_links = {
    "link-${local.vnet_name}" = {
      ruleset            = local.frs_name
      virtual_network_id = module.network.vnet_id
      metadata           = { scope = "example-vnet" }
    }
  }
}
```

## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.17.0, < 2.0.0 |
| <a name="requirement_azurerm"></a> [azurerm](#requirement\_azurerm) | >= 5.0.0, < 6.0.0 |

## Providers

No providers.

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| <a name="module_network"></a> [network](#module\_network) | libre-devops/network/azurerm | ~> 5.0 |
| <a name="module_private_dns_resolver"></a> [private\_dns\_resolver](#module\_private\_dns\_resolver) | ../../ | n/a |
| <a name="module_rg"></a> [rg](#module\_rg) | libre-devops/rg/azurerm | ~> 5.0 |
| <a name="module_tags"></a> [tags](#module\_tags) | libre-devops/tags/azurerm | ~> 4.0 |

## Resources

No resources.

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_deployed_branch"></a> [deployed\_branch](#input\_deployed\_branch) | Git branch the deployment came from. Auto-filled in CI from TF\_VAR\_deployed\_branch. | `string` | `""` | no |
| <a name="input_deployed_repo"></a> [deployed\_repo](#input\_deployed\_repo) | Repository URL the deployment came from. Auto-filled in CI from TF\_VAR\_deployed\_repo. | `string` | `""` | no |
| <a name="input_loc"></a> [loc](#input\_loc) | Outfix: short Azure region code used in resource names (for example uks). | `string` | `"uks"` | no |
| <a name="input_regions"></a> [regions](#input\_regions) | Map of short region codes to Azure region slugs. | `map(string)` | <pre>{<br/>  "eus": "eastus",<br/>  "euw": "westeurope",<br/>  "uks": "uksouth",<br/>  "ukw": "ukwest"<br/>}</pre> | no |
| <a name="input_short"></a> [short](#input\_short) | Infix: short product code used in resource names. | `string` | `"ldo"` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_forwarding_rule_ids"></a> [forwarding\_rule\_ids](#output\_forwarding\_rule\_ids) | Map of forwarding rule name to id. |
| <a name="output_forwarding_ruleset_ids"></a> [forwarding\_ruleset\_ids](#output\_forwarding\_ruleset\_ids) | Map of forwarding ruleset name to id. |
| <a name="output_inbound_endpoint_ips"></a> [inbound\_endpoint\_ips](#output\_inbound\_endpoint\_ips) | Map of inbound endpoint name to the IP DNS queries are sent to. |
| <a name="output_resolver_ids"></a> [resolver\_ids](#output\_resolver\_ids) | Map of resolver name to id. |
| <a name="output_virtual_network_link_ids"></a> [virtual\_network\_link\_ids](#output\_virtual\_network\_link\_ids) | Map of vnet link name to id. |
<!-- END_TF_DOCS -->
