<!--
  Header for the minimal example README. Edit this file, then run `just docs`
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

# Minimal example

The smallest useful call to this module: one dashboard with a single Markdown tile, built in HCL
with `jsonencode()`, in its own resource group. The environment comes from the Terraform workspace
(`terraform.workspace`), not a variable. Run it with `just e2e minimal`, which applies the stack then
always destroys it. Dashboards have no meter of their own, so it costs nothing to run.

[![Terraform Registry](https://img.shields.io/badge/registry-libre--devops-7B42BC?logo=terraform&logoColor=white)](https://registry.terraform.io/namespaces/libre-devops)

<!-- BEGIN_TF_DOCS -->
## Example configuration

```hcl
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
| <a name="input_regions"></a> [regions](#input\_regions) | Map of short region codes to Azure region slugs. | `map(string)` | <pre>{<br/>  "eus": "eastus",<br/>  "euw": "westeurope",<br/>  "uks": "uksouth",<br/>  "ukw": "ukwest"<br/>}</pre> | no |
| <a name="input_short"></a> [short](#input\_short) | Infix: short product code used in resource names. | `string` | `"ldo"` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_ids"></a> [ids](#output\_ids) | Map of dashboard key to resource id. |
| <a name="output_names"></a> [names](#output\_names) | Map of dashboard key to resource name. |
<!-- END_TF_DOCS -->
