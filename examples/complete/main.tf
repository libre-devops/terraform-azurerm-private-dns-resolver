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
  version = "~> 4.0"

  resource_groups = [{ name = local.rg_name, location = local.location, tags = module.tags.tags }]
}

# Inbound and outbound endpoints each need their OWN dedicated subnet delegated to
# Microsoft.Network/dnsResolvers.
module "network" {
  source  = "libre-devops/network/azurerm"
  version = "~> 4.0"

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
