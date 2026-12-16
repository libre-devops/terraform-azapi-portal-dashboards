# -------------------------------------------------------------------------------------------------
# Shared Azure portal dashboards (Microsoft.Portal/dashboards).
#
# azurerm has azurerm_portal_dashboard, but it is built on the 2019-01-01-preview API, whose lenses
# and parts are objects keyed "0", "1", while the portal exports them as arrays. This module calls
# the API through azapi, so the api-version is a variable and the portal's export goes in as it is.
# -------------------------------------------------------------------------------------------------

locals {
  # "UK South" and "uksouth" both validate; ARM wants the latter.
  location = lower(replace(var.location, " ", ""))

  retry = var.retry_error_message_regex == null ? null : { error_message_regex = var.retry_error_message_regex }

  # Each dashboard's JSON, decoded once. The variable's validation has checked that it parses.
  decoded = { for k, d in var.dashboards : k => jsondecode(d.json) }

  # The properties: the properties object of an exported file ({ properties, name, type, location,
  # tags, apiVersion }) or of an ARM GET, or else the JSON itself, taken to be a bare properties
  # object as azurerm_portal_dashboard's dashboard_properties is.
  properties = { for k, raw in local.decoded : k => try(raw.properties, raw) }

  # Lenses, and the parts in each, as arrays. The 2019-01-01-preview form keys them "0", "1" in an
  # object; those are put in numeric key order, so "10" follows "9". The sort key carries the
  # original key after a "|" so keys such as "01" are still found. Anything else is passed through
  # unchanged for the precondition to report.
  lenses = {
    for k, p in local.properties : k => try([
      for lens in try(
        [for s in sort([for key in keys(p.lenses) : format("%010d|%s", tonumber(key), key)]) : p.lenses[split("|", s)[1]]],
        p.lenses,
        ) : merge(lens, {
          parts = try(
            [for s in sort([for key in keys(lens.parts) : format("%010d|%s", tonumber(key), key)]) : lens.parts[split("|", s)[1]]],
            lens.parts,
          )
      })
    ], try(p.lenses, null))
  }

  # What is sent: every property but provisioningState (read-only, present in an ARM GET), with the
  # lenses as arrays.
  body_properties = {
    for k, p in local.properties : k => try(merge(
      { for name, value in p : name => value if !contains(["lenses", "provisioningState"], name) },
      { lenses = local.lenses[k] },
    ), {})
  }

  # display_name values set on more than one dashboard, compared without case or surrounding spaces
  # and each reported once, as first written. Only explicit values are compared, so the check never
  # waits on JSON that is known only after apply.
  repeated_display_names = sort([
    for title, spellings in {
      for d in values(var.dashboards) : lower(trimspace(d.display_name)) => trimspace(d.display_name)... if d.display_name != null
    } : spellings[0] if length(spellings) > 1
  ])

  # The title the portal shows: display_name, then the JSON's own hidden-title tag, then the key.
  display_names = {
    for k, d in var.dashboards : k => coalesce(
      d.display_name == null ? null : trimspace(d.display_name),
      try(trimspace(local.decoded[k].tags["hidden-title"]), null),
      k,
    )
  }

  # The dashboard's shape, checked here rather than by azapi's schema, which knows only the
  # Markdown tile (see schema_validation_enabled). Each step assumes the ones before it passed.
  shape = {
    for k, raw in local.decoded : k => {
      arm_template = can(raw["$schema"]) && can(raw.resources)
      workbook     = can(regex("^Notebook/", raw.version))
      object       = startswith(try(jsonencode(local.properties[k]), ""), "{")
      has_lenses   = can(local.properties[k].lenses)
      lenses_form = (
        startswith(try(jsonencode(local.properties[k].lenses), ""), "[") ||
        try(alltrue([for key in keys(local.properties[k].lenses) : can(regex("^[0-9]+$", key))]), false)
      )
      lenses_valid = try(alltrue([
        for lens in local.lenses[k] : can(tonumber(lens.order)) && startswith(jsonencode(lens.parts), "[")
      ]), false)
      parts_valid = try(alltrue(flatten([
        for lens in local.lenses[k] : [
          for part in lens.parts : [for f in ["x", "y", "colSpan", "rowSpan"] : can(tonumber(part.position[f]))]
        ]
      ])), false)
    }
  }

  problems = {
    for k, s in local.shape : k => (
      s.arm_template ? ["it is an ARM deployment template: pass the Microsoft.Portal/dashboards resource from its resources list instead (with its [parameters()] expressions replaced), or that resource's properties"] :
      s.workbook ? ["it is an Azure Monitor workbook (Microsoft.Insights/workbooks), not a dashboard"] :
      !s.object ? ["it must be a JSON object: an exported dashboard, or its properties"] :
      !s.has_lenses ? ["no lenses found, at properties.lenses or at the top level"] :
      !s.lenses_form ? ["lenses must be an array, or an object keyed \"0\", \"1\""] :
      !s.lenses_valid ? ["every lens needs a numeric order and its parts as an array, or as an object keyed \"0\", \"1\""] :
      !s.parts_valid ? ["every part needs a position with numeric x, y, colSpan and rowSpan"] :
      []
    )
  }
}

resource "azapi_resource" "this" {
  for_each = var.dashboards

  type      = "Microsoft.Portal/dashboards@${var.dashboard_api_version}"
  name      = coalesce(each.value.name, each.key)
  parent_id = var.resource_group_id
  location  = local.location
  tags      = merge(var.tags, each.value.tags, { "hidden-title" = local.display_names[each.key] })

  body = {
    properties = local.body_properties[each.key]
  }

  schema_validation_enabled = var.schema_validation_enabled

  retry = local.retry

  timeouts {
    create = each.value.timeouts.create
    read   = each.value.timeouts.read
    update = each.value.timeouts.update
    delete = each.value.timeouts.delete
  }

  lifecycle {
    precondition {
      condition     = length(local.problems[each.key]) == 0
      error_message = "Dashboard ${each.key} cannot be sent: ${join("; ", local.problems[each.key])}."
    }
  }
}
