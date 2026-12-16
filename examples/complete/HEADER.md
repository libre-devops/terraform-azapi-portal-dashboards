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
