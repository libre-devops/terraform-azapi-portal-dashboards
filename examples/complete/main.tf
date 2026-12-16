# Complete call: three dashboards in one resource group, one for each way of supplying the JSON.
#
#   operations  a file shaped like the portal's Export > Download, through templatefile() so the
#               resource group id is filled in rather than hard-coded
#   metrics     built in HCL with jsonencode(), with a metrics chart when metric_chart is set
#   legacy      lenses and parts keyed "0", "1", as azurerm_portal_dashboard takes them, with its
#               own resource name and timeouts
#
# The environment comes from the Terraform workspace (terraform.workspace), not a variable.
locals {
  location = lookup(var.regions, var.loc, "uksouth")
  rg_name  = "rg-${var.short}-${var.loc}-${terraform.workspace}-001"
  prefix   = "dash-${var.short}-${var.loc}-${terraform.workspace}"

  tags = {
    environment = terraform.workspace
    application = "terraform-azapi-portal-dashboards"
    managedBy   = "terraform"
  }

  # A metrics chart tile, in the form Microsoft's dashboard structure docs show, for metric_chart.
  metric_parts = [
    for c in var.metric_chart == null ? [] : [var.metric_chart] : {
      position = { x = 0, y = 2, colSpan = 6, rowSpan = 4 }
      metadata = {
        inputs = [{
          name = "queryInputs"
          value = {
            timespan  = { duration = "PT1H" }
            id        = c.resource_id
            chartType = 0
            metrics   = [{ name = c.metric_name, resourceId = c.resource_id }]
          }
        }]
        type = "Extension/Microsoft_Azure_Monitoring/PartType/MetricsChartPart"
      }
    }
  ]
}

module "rg" {
  source  = "libre-devops/rg/azurerm"
  version = "~> 5.0"

  resource_groups = [{ name = local.rg_name, location = local.location, tags = local.tags }]
}

module "dashboards" {
  source = "../../"

  resource_group_id = module.rg.ids[local.rg_name]
  location          = local.location
  tags              = local.tags

  # Both at their defaults, shown for completeness. Every dashboards API version is a preview, and
  # azapi's schema knows only the Markdown tile, so its validation stays off for chart tiles.
  dashboard_api_version     = "2025-04-01-preview"
  schema_validation_enabled = false

  dashboards = {
    "${local.prefix}-ops" = {
      json = templatefile("${path.module}/dashboards/operations.json.tftpl", {
        environment       = terraform.workspace
        resource_group_id = module.rg.ids[local.rg_name]
      })
    }

    "${local.prefix}-metrics" = {
      display_name = "Metrics (${terraform.workspace})"
      tags         = { owner = "platform" }
      json = jsonencode({
        lenses = [{
          order = 0
          parts = concat([{
            position = { x = 0, y = 0, colSpan = 6, rowSpan = 2 }
            metadata = {
              inputs = []
              type   = "Extension/HubsExtension/PartType/MarkdownPart"
              settings = {
                content = {
                  content        = var.metric_chart == null ? "Set metric_chart to add a metrics chart below." : "Metric ${var.metric_chart.metric_name}, past hour."
                  title          = "Metrics"
                  subtitle       = ""
                  markdownSource = 1
                }
              }
            }
          }], local.metric_parts)
        }]
        metadata = {}
      })
    }

    legacy = {
      name         = "${local.prefix}-legacy"
      display_name = "Legacy form"
      json         = file("${path.module}/dashboards/legacy.json")
      timeouts     = { create = "10m", update = "10m", delete = "10m" }
    }
  }
}
