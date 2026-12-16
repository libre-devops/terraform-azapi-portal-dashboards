# Minimal call: one dashboard holding a single Markdown tile, built in HCL, in its own resource
# group. The environment comes from the Terraform workspace (terraform.workspace), not a variable.
locals {
  location       = lookup(var.regions, var.loc, "uksouth")
  rg_name        = "rg-${var.short}-${var.loc}-${terraform.workspace}-001"
  dashboard_name = "dash-${var.short}-${var.loc}-${terraform.workspace}-001"

  tags = {
    environment = terraform.workspace
    application = "terraform-azapi-portal-dashboards"
    managedBy   = "terraform"
  }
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

  dashboards = {
    (local.dashboard_name) = {
      display_name = "Welcome"
      json = jsonencode({
        lenses = [{
          order = 0
          parts = [{
            position = { x = 0, y = 0, colSpan = 6, rowSpan = 3 }
            metadata = {
              inputs = []
              type   = "Extension/HubsExtension/PartType/MarkdownPart"
              settings = {
                content = {
                  content        = "## Welcome\nThis dashboard is managed by Terraform. Edits made in the portal are replaced on the next apply."
                  title          = "Welcome"
                  subtitle       = terraform.workspace
                  markdownSource = 1
                }
              }
            }
          }]
        }]
        metadata = {}
      })
    }
  }
}
