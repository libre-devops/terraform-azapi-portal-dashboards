# check blocks run after every plan and apply and warn, without blocking, when an invariant does not
# hold. Hard failures are the variable validations and the resource's precondition instead. A check
# here reads only values known at plan, so it never turns into a "known after apply" warning, or a
# failed plan-mode test in a caller's own suite, when a dashboard's JSON holds ids created in the
# same apply.

# Two dashboards with the same title cannot be told apart in the portal's list of dashboards.
check "distinct_display_names" {
  assert {
    condition     = length(local.repeated_display_names) == 0
    error_message = "More than one dashboard sets display_name to ${join(", ", formatlist("\"%s\"", local.repeated_display_names))}, so the portal lists them under one title (advisory)."
  }
}
