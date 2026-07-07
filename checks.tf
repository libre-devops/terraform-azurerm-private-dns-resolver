# check blocks run after every plan and apply and emit a warning (without blocking) when an
# invariant is violated.

# A ruleset without rules forwards nothing, and a ruleset without a vnet link applies to
# nothing: both deploy fine and silently do nothing, so surface them.
check "rulesets_are_wired" {
  assert {
    condition = alltrue([
      for rs_name in keys(var.forwarding_rulesets) :
      anytrue([for r in values(var.forwarding_rules) : r.ruleset == rs_name]) &&
      anytrue([for l in values(var.virtual_network_links) : l.ruleset == rs_name])
    ])
    error_message = "A forwarding ruleset has no in-module forwarding rule or no in-module vnet link; it deploys but resolves nothing. Wire rules and links to it (or manage them elsewhere by id, in which case this warning is informational)."
  }
}

# The resolver family bills per endpoint hour whether or not queries flow: an endpoint that no
# ruleset consumes (outbound) is pure cost.
check "outbound_endpoints_are_consumed" {
  assert {
    condition = alltrue([
      for ep_name in keys(var.outbound_endpoints) :
      anytrue([for rs in values(var.forwarding_rulesets) : contains(rs.outbound_endpoints, ep_name)])
    ])
    error_message = "An outbound endpoint is not consumed by any in-module ruleset; endpoints bill hourly whether used or not (external rulesets by id are invisible to this warning)."
  }
}
