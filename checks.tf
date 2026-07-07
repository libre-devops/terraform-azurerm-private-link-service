# check blocks run after every plan and apply and emit a warning (without blocking) when an
# invariant is violated.

# A PLS with unrestricted visibility is discoverable by ANY Azure subscription (connections
# still need approval, but the service name and alias leak). Restricting visibility is free
# security when the consumer set is known; surface the open ones.
check "unrestricted_visibility_is_visible" {
  assert {
    condition = alltrue([
      for s in values(var.private_link_services) :
      length(s.visibility_subscription_ids) > 0
    ])
    error_message = "A private link service has no visibility_subscription_ids: any Azure subscription can discover it (connections still need approval). List the consumer subscriptions unless the service is deliberately public."
  }
}
