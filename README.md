<!--
  Keep the title and badges OUTSIDE the centered <div>: the Terraform Registry's markdown renderer
  does not parse markdown inside an HTML block, so a # heading or [![badge]] in the div renders as
  literal text on the registry. Only the logo (HTML) goes in the div.
-->
<div align="center">
  <a href="https://libredevops.org">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://libredevops.org/assets/libre-devops-white.png">
      <img alt="Libre DevOps" src="https://libredevops.org/assets/libre-devops-black.png" width="300">
    </picture>
  </a>
</div>

# Azure Portal Dashboards (azapi)

Shared Azure portal dashboards as code. Drop in the JSON the portal exports, or build it in HCL, and
the module creates the dashboards in one resource group through azapi.

[![CI](https://github.com/libre-devops/terraform-azapi-portal-dashboards/actions/workflows/ci.yml/badge.svg)](https://github.com/libre-devops/terraform-azapi-portal-dashboards/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/libre-devops/terraform-azapi-portal-dashboards?sort=semver&label=release)](https://github.com/libre-devops/terraform-azapi-portal-dashboards/releases/latest)
[![Terraform Registry](https://img.shields.io/badge/registry-libre--devops-7B42BC?logo=terraform&logoColor=white)](https://registry.terraform.io/namespaces/libre-devops)
[![License](https://img.shields.io/github/license/libre-devops/terraform-azapi-portal-dashboards)](./LICENSE)

---

## Usage

```hcl
module "dashboards" {
  source  = "libre-devops/portal-dashboards/azapi"
  version = "~> 4.0"

  resource_group_id = module.rg.ids[local.rg_name]
  location          = local.location
  tags              = module.tags.tags

  dashboards = {
    (local.dashboard_name) = {
      json = templatefile("${path.module}/dashboards/operations.json.tftpl", {
        resource_group_id = module.rg.ids[local.rg_name]
      })
    }
  }
}
```

Grant people access to the dashboards with the
[role-assignment module](https://registry.terraform.io/modules/libre-devops/role-assignment/azurerm),
using the `ids` output (see [Sharing](#sharing)).

## Why azapi, not azurerm_portal_dashboard

azurerm's `azurerm_portal_dashboard` is built on the 2019-01-01-preview API. That version keys
lenses and parts in objects (`"0"`, `"1"`), while the portal's Export > Download gives them as
arrays, so an exported dashboard cannot be pasted into it as it is. This module calls
`Microsoft.Portal/dashboards` through azapi instead. The api-version is a variable
(`dashboard_api_version`, default `2025-04-01-preview`, the newest the resource provider offers;
every version of this API is a preview), and both forms of JSON are accepted.

## Getting a dashboard's JSON

1. Build the dashboard in the portal, then open it and choose **Export** > **Download**.
2. Save the file in your repository. It holds the subscription, resource group and resource ids of
   wherever it was built. Replace them with `${...}` placeholders and read the file with
   `templatefile()`, passing the ids by reference, so the same file works in every environment.
3. Pass the result as a dashboard's `json`.

The module takes the dashboard's `properties` (its lenses and metadata) and the `hidden-title` tag
from the file. It ignores the rest of the wrapper: `name`, `type`, `location` (which the export sets
to `INSERT LOCATION`), `apiVersion` and any other tags. The resource group, location, name and
api-version are the module's.

Also accepted:

- a bare properties object (`{ "lenses": [...], "metadata": {...} }`), such as
  `azurerm_portal_dashboard`'s `dashboard_properties`;
- lenses and parts keyed `"0"`, `"1"` (the 2019-01-01-preview form), which are turned into arrays
  in numeric key order;
- the body of an ARM GET, whose read-only `provisioningState` is dropped;
- `jsonencode()` of an HCL object, which is the easy way to build tiles from variables or to add a
  tile only when something is set (see the complete example).

Refused at plan, with the reason: an ARM deployment template (pass the dashboard resource inside
it instead, with its `[parameters()]` expressions replaced), an Azure Monitor workbook
(`Microsoft.Insights/workbooks`), JSON with no lenses, lenses or parts in any other form, a lens
without a numeric `order`, and a part without a `position` holding `x`, `y`, `colSpan` and
`rowSpan`. Read a file that holds `${...}` placeholders with `templatefile()`, not `file()`: the
module cannot tell a placeholder left in by mistake from text meant to be there, so it sends what it
is given.

## Markdown tiles and the API version

Microsoft describes the Markdown tile two ways. The examples on Microsoft Learn, and dashboards
exported in that form, put the text at `settings.content.settings.content`. The 2025-04-01-preview
API, this module's default, puts it at `settings.content.content`, with `markdownSource` and
`markdownUri` beside it. The module sends every tile exactly as given and converts neither form to
the other.

A live test on 16 Dec 2026 showed Azure does not mind either. Dashboards with each form, created at
2025-04-01-preview, were stored and returned unchanged when read at 2025-04-01-preview,
2022-12-01-preview and 2019-01-01-preview, and a second plan showed no changes. The api-version
changes only the form of the lenses and parts themselves: arrays from 2020-09-01-preview on, objects
keyed `"0"`, `"1"` at 2019-01-01-preview. The test did not open the dashboards in the portal, so it
says nothing about how each form is drawn there.

## azapi's schema validation is off by default

azapi can check a body against the schema embedded in the provider (`schema_validation_enabled`).
For dashboards, that schema gets in the way:

- It knows only the Markdown tile. Any other tile type (a metrics chart, a resource tile, a log
  query) fails validation at plan.
- It checks names against the API spec's `^[a-zA-Z0-9-]{3,24}$`, so the 36-character GUIDs the
  portal names dashboards with fail too.
- It holds Markdown tiles to the shape of the api-version in use (see above).

So `schema_validation_enabled` defaults to `false`, and the module checks the structure itself
(lenses, parts and positions), as described in
[Getting a dashboard's JSON](#getting-a-dashboards-json). Turn azapi's validation on only for
dashboards made of Markdown tiles alone.

## Names and titles

A dashboard's resource name defaults to its key, and `name` overrides it. The module allows 3 to 64
letters, digits and hyphens, the length range the API spec gives. Microsoft's sources disagree
here: the resource naming rules page allows up to 160 characters, while the spec's own pattern
allows only 24, which the portal's 36-character GUID names already break.

The title the portal shows comes from the `hidden-title` tag, which can hold any characters. The
module sets it from `display_name`, then from the `hidden-title` tag in the JSON, then from the key.
A check warns, without failing, when two dashboards set the same `display_name`, since the portal
would list them under one title. Each dashboard can carry up to 50 tags, Azure's limit, counting the
module's tags, its own and `hidden-title`.

## Editing dashboards in the portal

Terraform owns each dashboard. Tiles that someone edits and saves in the portal show as drift in the
next plan, and the apply puts the JSON back. To keep an edit, export the dashboard again and commit
the file. To hand a dashboard over to the portal for good, take it out of the `dashboards` map and
add a `removed` block with `destroy = false` for it, so Terraform forgets it without deleting it.

There is deliberately no switch to ignore portal edits. azapi's `ignore_body_changes` was tried for
it, and in a live test the next update rebuilt the ignored tiles from the live dashboard through
azapi's embedded schema: a Markdown tile in the form the api-version does not describe lost its
text.

## Sharing

The dashboards this module creates are shared dashboards: Azure resources, visible to whoever Azure
RBAC lets read them. Microsoft's sharing guide names the built-in Reader role to view one and
Contributor to change it, or a custom role with `Microsoft.Portal/Dashboards/Read` and
`Microsoft.Portal/Dashboards/Write`, at the dashboard, its resource group or higher. Grant them with
the role-assignment module, using this module's `ids` output for a single dashboard. The portal's
own Share button publishes into a resource group named `dashboards` by default, but any resource
group works.

## Moving from azurerm_portal_dashboard

Keep the existing dashboard and hand it to this module without recreating it. This was tested end
to end on 16 Dec 2026 (azurerm 5.16, azapi 2.14), on a dashboard with a GUID name and keyed Markdown,
video and metrics tiles: it came out identical, and later plans were clean.

1. Pass the old `dashboard_properties` JSON as the dashboard's `json`; the keyed form is accepted.
   Set `name` to the existing resource name, `display_name` to its title (azurerm keeps it in the
   `hidden-title` tag), and the module's `tags` to the rest of its tags.
2. Stop managing the old resource, and import the dashboard into the module:

```hcl
removed {
  from = azurerm_portal_dashboard.operations

  lifecycle {
    destroy = false
  }
}

import {
  to = module.dashboards.azapi_resource.this["operations"]
  id = "${module.rg.ids[local.rg_name]}/providers/Microsoft.Portal/dashboards/${local.dashboard_name}?api-version=2025-04-01-preview"
}
```

3. Run that one plan and apply with azapi's no-op suppression off, by setting
   `ARM_IGNORE_NO_OP_CHANGES=false` in the environment (or `ignore_no_op_changes = false` in the
   azapi provider block). Expect the plan to show the dashboard's Markdown text being written back.
4. Remove the `removed` and `import` blocks, and the setting. The next plan shows no changes.

Step 3 matters. azapi builds an imported dashboard's state through its embedded schema, which drops
the text of Markdown tiles in the form the api-version does not describe. With no-op suppression on,
azapi sees the JSON matching the live dashboard and sends that stripped copy instead with the import's
first update, so the tiles lose their text (a second apply puts it back). With it off, the JSON is
sent as written.

## Cost

A shared dashboard has no meter of its own on the Azure retail price list. The tiles show data from
other resources, which are billed as usual.

## Examples

- [`examples/minimal`](./examples/minimal): one dashboard with a single Markdown tile, built in HCL.
- [`examples/complete`](./examples/complete): three dashboards, one per way of supplying the JSON:
  an exported file through `templatefile()`, a dashboard built in HCL with an optional metrics chart,
  and the keyed form `azurerm_portal_dashboard` takes.

Neither example deploys anything but a resource group and dashboards.

## Developing

Local work needs **PowerShell 7+** and **[`just`](https://github.com/casey/just)**, because the recipes
wrap the [LibreDevOpsHelpers](https://www.powershellgallery.com/packages/LibreDevOpsHelpers)
PowerShell module (the same engine the `libre-devops/terraform-azure` action runs in CI). Install
just with `brew install just`, or `uv tool add rust-just` then `uv run just <recipe>`.

Run `just` to list recipes: `just update-ldo-pwsh` (install or force-update LibreDevOpsHelpers from
PSGallery), `just validate`, `just scan` (Trivy only), `just pwsh-analyze` (PSScriptAnalyzer only),
`just schema-coverage` (every provider argument and block exposed; needs uv), `just plan`,
`just apply`, `just destroy`, `just e2e`, `just test`, and `just docs` (the
plan/apply/destroy recipes mirror the action, including the storage firewall dance; `just e2e`
applies an example then always destroys it, defaulting to `minimal`, so nothing is left running).
Releasing is also `just`:
`just increment-release [patch|minor|major]` bumps, tags, and publishes a GitHub release, and the
Terraform Registry picks up the tag.

## Security scan exceptions

This module is scanned with [Trivy](https://github.com/aquasecurity/trivy); HIGH and CRITICAL
findings fail the build. Any waiver is a deliberate, reviewed decision, never a way to quiet a
finding that should be fixed. Waivers live in [`.trivyignore.yaml`](./.trivyignore.yaml) (the
machine-applied source of truth, passed to Trivy with `--ignorefile`) and are mirrored in the table
below so the reason is auditable.

| Trivy ID | Resource | Finding | Justification |
|----------|----------|---------|---------------|
| _None_   |          |         |               |

To add an exception: add an entry to `.trivyignore.yaml` (`id`, optional `paths` to scope it, and a
`statement` recording why), then add a matching row here. Where the finding is out of this module's
scope, point the justification at the Libre DevOps module that does address it (for example the
private-endpoint module). Both the file and this table are reviewed in the pull request.

## Reference

The Requirements, Providers, Inputs, Outputs, and Resources below are generated by `terraform-docs`.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.17.0, < 2.0.0 |
| <a name="requirement_azapi"></a> [azapi](#requirement\_azapi) | >= 2.6.1, < 3.0.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_azapi"></a> [azapi](#provider\_azapi) | >= 2.6.1, < 3.0.0 |

## Modules

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [azapi_resource.this](https://registry.terraform.io/providers/Azure/azapi/latest/docs/resources/resource) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_dashboard_api_version"></a> [dashboard\_api\_version](#input\_dashboard\_api\_version) | api-version for Microsoft.Portal/dashboards. Defaults to 2025-04-01-preview, the newest the resource<br/>provider offers (every version of this API is a preview). The portal's Export > Download writes<br/>2022-12-01-preview into the file, which this module ignores: the version used is the one set here.<br/>Bump it from the root module when Microsoft publishes another. | `string` | `"2025-04-01-preview"` | no |
| <a name="input_dashboards"></a> [dashboards](#input\_dashboards) | Shared dashboards to create in the resource group, keyed by a name of your choosing.<br/><br/>- json: the dashboard as JSON. Pass the file the portal's Export > Download gives you, through<br/>  file() or, to swap hard-coded subscription and resource ids for your own, templatefile(). A bare<br/>  properties object ({ "lenses": [...], "metadata": {...} }) works too, as does jsonencode() of an<br/>  HCL object. Lenses and parts keyed "0", "1" (the 2019-01-01-preview form azurerm\_portal\_dashboard<br/>  takes) are turned into arrays. Only the properties are used: the file's name, type, location,<br/>  apiVersion and tags are ignored, except the hidden-title tag (see display\_name).<br/>- name: the dashboard's resource name: 3 to 64 letters, digits and hyphens. Defaults to the key.<br/>- display\_name: the title the portal shows, set as the hidden-title tag. Defaults to the<br/>  hidden-title tag in the JSON, then to the key. Up to 256 characters.<br/>- tags: tags for this dashboard, merged over the module's tags. With those and hidden-title, at<br/>  most 50, Azure's limit.<br/>- timeouts: azapi operation timeouts, as durations such as "30m". Unset ones keep azapi's defaults. | <pre>map(object({<br/>    json         = string<br/>    name         = optional(string)<br/>    display_name = optional(string)<br/>    tags         = optional(map(string), {})<br/>    timeouts = optional(object({<br/>      create = optional(string)<br/>      read   = optional(string)<br/>      update = optional(string)<br/>      delete = optional(string)<br/>    }), {})<br/>  }))</pre> | `{}` | no |
| <a name="input_location"></a> [location](#input\_location) | Azure region for the dashboards. Display names such as "UK South" are accepted too. | `string` | n/a | yes |
| <a name="input_resource_group_id"></a> [resource\_group\_id](#input\_resource\_group\_id) | Resource id of the resource group to create the dashboards in. The name and subscription are parsed from it (pass the rg module's ids output). | `string` | n/a | yes |
| <a name="input_retry_error_message_regex"></a> [retry\_error\_message\_regex](#input\_retry\_error\_message\_regex) | Regular expressions azapi retries on when a dashboard call fails, on top of its own retries for throttling and transient errors. Null (the default) adds none. | `list(string)` | `null` | no |
| <a name="input_schema_validation_enabled"></a> [schema\_validation\_enabled](#input\_schema\_validation\_enabled) | Validate each dashboard against the schema embedded in the azapi provider at plan. Off by default,<br/>because that schema describes only the Markdown tile: any other tile type (a metrics chart, a<br/>resource tile, a log query) fails validation. It also checks names against the API spec's<br/>^[a-zA-Z0-9-]{3,24}$, which the 36-character GUIDs the portal names dashboards with do not match,<br/>and it holds Markdown tiles to the shape of dashboard\_api\_version (see the README). Turn it on only<br/>for dashboards made of Markdown tiles alone. | `bool` | `false` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags applied to every dashboard. Each dashboard's own tags are merged over these, and the hidden-title tag over both. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_display_names"></a> [display\_names](#output\_display\_names) | Map of dashboard key to the title the portal shows (its hidden-title tag). |
| <a name="output_ids"></a> [ids](#output\_ids) | Map of dashboard key to its resource id, for role assignments that share it. |
| <a name="output_names"></a> [names](#output\_names) | Map of dashboard key to its resource name. |
| <a name="output_tags"></a> [tags](#output\_tags) | Map of dashboard key to its tags, hidden-title included. |
<!-- END_TF_DOCS -->
