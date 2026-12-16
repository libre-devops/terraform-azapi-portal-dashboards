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

Three dashboards in one resource group, one for each way of supplying the JSON:

- `operations`: [`dashboards/operations.json.tftpl`](./dashboards/operations.json.tftpl), shaped
  like the portal's Export > Download, read with `templatefile()` so the resource group id is filled
  in by reference rather than hard-coded.
- `metrics`: built in HCL with `jsonencode()`. Set `metric_chart` to a resource id and one of its
  platform metrics to add a metrics chart; left null, the example creates nothing to monitor.
- `legacy`: [`dashboards/legacy.json`](./dashboards/legacy.json), with lenses and parts keyed
  `"0"`, `"1"` as `azurerm_portal_dashboard` takes them, and its own resource name and timeouts.

The environment comes from the Terraform workspace (`terraform.workspace`), not a variable. Run it
with `just e2e complete`, which applies the stack then always destroys it. Dashboards have no meter
of their own, so it costs nothing to run.

[![Terraform Registry](https://img.shields.io/badge/registry-libre--devops-7B42BC?logo=terraform&logoColor=white)](https://registry.terraform.io/namespaces/libre-devops)

<!-- BEGIN_TF_DOCS -->
## Example configuration

```hcl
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
```

## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.17.0, < 2.0.0 |
| <a name="requirement_azapi"></a> [azapi](#requirement\_azapi) | >= 2.6.1, < 3.0.0 |
| <a name="requirement_azurerm"></a> [azurerm](#requirement\_azurerm) | >= 5.0.0, < 6.0.0 |

## Providers

No providers.

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| <a name="module_dashboards"></a> [dashboards](#module\_dashboards) | ../../ | n/a |
| <a name="module_rg"></a> [rg](#module\_rg) | libre-devops/rg/azurerm | ~> 5.0 |

## Resources

No resources.

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_loc"></a> [loc](#input\_loc) | Outfix: short Azure region code used in resource names (for example uks). | `string` | `"uks"` | no |
| <a name="input_metric_chart"></a> [metric\_chart](#input\_metric\_chart) | A resource and one of its platform metrics (for example a Key Vault's id and ServiceApiHit) to chart on the metrics dashboard. Null leaves the chart out, so the example creates nothing to monitor. | <pre>object({<br/>    resource_id = string<br/>    metric_name = string<br/>  })</pre> | `null` | no |
| <a name="input_regions"></a> [regions](#input\_regions) | Map of short region codes to Azure region slugs. | `map(string)` | <pre>{<br/>  "eus": "eastus",<br/>  "euw": "westeurope",<br/>  "uks": "uksouth",<br/>  "ukw": "ukwest"<br/>}</pre> | no |
| <a name="input_short"></a> [short](#input\_short) | Infix: short product code used in resource names. | `string` | `"ldo"` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_display_names"></a> [display\_names](#output\_display\_names) | Map of dashboard key to the title the portal shows. |
| <a name="output_ids"></a> [ids](#output\_ids) | Map of dashboard key to resource id. |
| <a name="output_names"></a> [names](#output\_names) | Map of dashboard key to resource name. |
<!-- END_TF_DOCS -->
