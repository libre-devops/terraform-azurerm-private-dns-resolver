locals {
  location   = lookup(var.regions, var.loc, "uksouth")
  rg_name    = "rg-${var.short}-${var.loc}-${terraform.workspace}-001"
  vnet_name  = "vnet-${var.short}-${var.loc}-${terraform.workspace}-001"
  dnspr_name = "dnspr-${var.short}-${var.loc}-${terraform.workspace}-001"
}

module "tags" {
  source  = "libre-devops/tags/azurerm"
  version = "~> 4.0"

  cost_centre     = "1888/67"
  owner           = "platform@example.com"
  deployed_branch = var.deployed_branch
  deployed_repo   = var.deployed_repo
}

module "rg" {
  source  = "libre-devops/rg/azurerm"
  version = "~> 4.0"

  resource_groups = [{ name = local.rg_name, location = local.location, tags = module.tags.tags }]
}

# The inbound endpoint needs a dedicated subnet delegated to Microsoft.Network/dnsResolvers.
module "network" {
  source  = "libre-devops/network/azurerm"
  version = "~> 4.0"

  resource_group_id = module.rg.ids[local.rg_name]
  location          = local.location
  tags              = module.tags.tags

  vnet_name     = local.vnet_name
  address_space = ["10.80.0.0/24"]

  subnets = {
    "snet-dnsin-${local.vnet_name}" = {
      address_prefixes = ["10.80.0.0/28"]
      delegations      = ["Microsoft.Network/dnsResolvers"]
    }
  }
}

# Minimal call: one resolver with one inbound endpoint, the smallest billable set that gives
# on-premises and peered networks an IP to resolve Azure private zones through.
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
    "in-${var.short}-${var.loc}-${terraform.workspace}-001" = {
      resolver  = local.dnspr_name
      subnet_id = module.network.subnet_ids["snet-dnsin-${local.vnet_name}"]
    }
  }
}
