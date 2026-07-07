# Plan-time tests for the module. The azurerm provider is mocked, so no credentials, no
# features block, and no cloud calls are needed:
#   terraform init -backend=false && terraform test
#
# The mock still runs provider plan validation, so ids must be real-shaped.

mock_provider "azurerm" {}

variables {
  resource_group_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-dnspr-01"
  location          = "uksouth"
  tags              = { Environment = "tst" }

  resolvers = {
    "dnspr-ldo-uks-tst-001" = {
      virtual_network_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-dnspr-01/providers/Microsoft.Network/virtualNetworks/vnet-ldo-uks-tst-001"
    }
  }

  inbound_endpoints = {
    "in-dnspr-ldo-uks-tst-001" = {
      resolver  = "dnspr-ldo-uks-tst-001"
      subnet_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-dnspr-01/providers/Microsoft.Network/virtualNetworks/vnet-ldo-uks-tst-001/subnets/snet-dnsin"
    }
  }

  outbound_endpoints = {
    "out-dnspr-ldo-uks-tst-001" = {
      resolver  = "dnspr-ldo-uks-tst-001"
      subnet_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-dnspr-01/providers/Microsoft.Network/virtualNetworks/vnet-ldo-uks-tst-001/subnets/snet-dnsout"
    }
  }

  forwarding_rulesets = {
    "dnsfrs-ldo-uks-tst-001" = {
      outbound_endpoints = ["out-dnspr-ldo-uks-tst-001"]
    }
  }

  forwarding_rules = {
    "rule-corp-to-onprem" = {
      ruleset     = "dnsfrs-ldo-uks-tst-001"
      domain_name = "corp.example.internal."

      target_dns_servers = [
        { ip_address = "192.0.2.53" },
        { ip_address = "192.0.2.54", port = 5353 },
      ]
    }

    "rule-force-tunnel-all" = {
      ruleset     = "dnsfrs-ldo-uks-tst-001"
      domain_name = "."
      enabled     = false

      target_dns_servers = [
        { ip_address = "192.0.2.53" },
      ]
    }
  }

  virtual_network_links = {
    "link-vnet-ldo-uks-tst-001" = {
      ruleset            = "dnsfrs-ldo-uks-tst-001"
      virtual_network_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-dnspr-01/providers/Microsoft.Network/virtualNetworks/vnet-ldo-uks-tst-001"
    }
  }
}

run "renders_the_full_family" {
  command = plan

  assert {
    condition     = length(azurerm_private_dns_resolver.this) == 1 && length(azurerm_private_dns_resolver_inbound_endpoint.this) == 1 && length(azurerm_private_dns_resolver_outbound_endpoint.this) == 1 && length(azurerm_private_dns_resolver_dns_forwarding_ruleset.this) == 1 && length(azurerm_private_dns_resolver_forwarding_rule.this) == 2 && length(azurerm_private_dns_resolver_virtual_network_link.this) == 1
    error_message = "All six resource kinds should plan: one each plus two forwarding rules."
  }

  assert {
    condition     = azurerm_private_dns_resolver_inbound_endpoint.this["in-dnspr-ldo-uks-tst-001"].ip_configurations[0].private_ip_allocation_method == "Dynamic"
    error_message = "The inbound endpoint allocation method should default to Dynamic."
  }

  assert {
    condition     = azurerm_private_dns_resolver_forwarding_rule.this["rule-corp-to-onprem"].target_dns_servers[1].port == 5353
    error_message = "A custom target port should render."
  }

  assert {
    condition     = azurerm_private_dns_resolver_forwarding_rule.this["rule-force-tunnel-all"].enabled == false
    error_message = "The wildcard rule should ship disabled."
  }

  assert {
    condition     = azurerm_private_dns_resolver_forwarding_rule.this["rule-corp-to-onprem"].target_dns_servers[0].port == 53
    error_message = "The target port should default to 53."
  }
}

run "warns_on_an_unwired_ruleset" {
  command = plan

  variables {
    forwarding_rules      = {}
    virtual_network_links = {}
  }

  expect_failures = [check.rulesets_are_wired]
}

run "warns_on_an_unconsumed_outbound_endpoint" {
  command = plan

  variables {
    forwarding_rulesets   = {}
    forwarding_rules      = {}
    virtual_network_links = {}
  }

  expect_failures = [check.outbound_endpoints_are_consumed]
}

run "rejects_both_resolver_key_and_id" {
  command = plan

  variables {
    inbound_endpoints = {
      "in-bad" = {
        resolver    = "dnspr-ldo-uks-tst-001"
        resolver_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg/providers/Microsoft.Network/dnsResolvers/dnspr-x"
        subnet_id   = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg/providers/Microsoft.Network/virtualNetworks/vnet-x/subnets/snet-x"
      }
    }
  }

  expect_failures = [var.inbound_endpoints]
}

run "rejects_an_unknown_ruleset_key" {
  command = plan

  variables {
    virtual_network_links = {
      "link-bad" = {
        ruleset            = "dnsfrs-absent"
        virtual_network_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg/providers/Microsoft.Network/virtualNetworks/vnet-x"
      }
    }
  }

  expect_failures = [var.virtual_network_links]
}

run "rejects_a_domain_without_the_trailing_dot" {
  command = plan

  variables {
    forwarding_rules = {
      "rule-bad" = {
        ruleset     = "dnsfrs-ldo-uks-tst-001"
        domain_name = "corp.example.internal"

        target_dns_servers = [{ ip_address = "192.0.2.53" }]
      }
    }
  }

  expect_failures = [var.forwarding_rules]
}

run "rejects_an_out_of_range_port" {
  command = plan

  variables {
    forwarding_rules = {
      "rule-bad" = {
        ruleset     = "dnsfrs-ldo-uks-tst-001"
        domain_name = "corp.example.internal."

        target_dns_servers = [{ ip_address = "192.0.2.53", port = 70000 }]
      }
    }
  }

  expect_failures = [var.forwarding_rules]
}

run "rejects_a_ruleset_without_endpoints" {
  command = plan

  variables {
    forwarding_rulesets = {
      "dnsfrs-bad" = {}
    }
    forwarding_rules      = {}
    virtual_network_links = {}
  }

  expect_failures = [var.forwarding_rulesets]
}

run "rejects_a_bad_allocation_method" {
  command = plan

  variables {
    inbound_endpoints = {
      "in-bad" = {
        resolver                     = "dnspr-ldo-uks-tst-001"
        subnet_id                    = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg/providers/Microsoft.Network/virtualNetworks/vnet-x/subnets/snet-x"
        private_ip_allocation_method = "Random"
      }
    }
  }

  expect_failures = [var.inbound_endpoints]
}
