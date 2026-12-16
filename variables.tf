variable "dashboard_api_version" {
  description = <<DESC
api-version for Microsoft.Portal/dashboards. Defaults to 2025-04-01-preview, the newest the resource
provider offers (every version of this API is a preview). The portal's Export > Download writes
2022-12-01-preview into the file, which this module ignores: the version used is the one set here.
Bump it from the root module when Microsoft publishes another.
DESC
  type        = string
  default     = "2025-04-01-preview"

  validation {
    condition     = can(regex("^[0-9]{4}-[0-9]{2}-[0-9]{2}(-preview)?$", var.dashboard_api_version))
    error_message = "dashboard_api_version must be an Azure api-version such as 2025-04-01-preview."
  }
}

variable "dashboards" {
  description = <<DESC
Shared dashboards to create in the resource group, keyed by a name of your choosing.

- json: the dashboard as JSON. Pass the file the portal's Export > Download gives you, through
  file() or, to swap hard-coded subscription and resource ids for your own, templatefile(). A bare
  properties object ({ "lenses": [...], "metadata": {...} }) works too, as does jsonencode() of an
  HCL object. Lenses and parts keyed "0", "1" (the 2019-01-01-preview form azurerm_portal_dashboard
  takes) are turned into arrays. Only the properties are used: the file's name, type, location,
  apiVersion and tags are ignored, except the hidden-title tag (see display_name).
- name: the dashboard's resource name: 3 to 64 letters, digits and hyphens. Defaults to the key.
- display_name: the title the portal shows, set as the hidden-title tag. Defaults to the
  hidden-title tag in the JSON, then to the key. Up to 256 characters.
- tags: tags for this dashboard, merged over the module's tags. With those and hidden-title, at
  most 50, Azure's limit.
- timeouts: azapi operation timeouts, as durations such as "30m". Unset ones keep azapi's defaults.
DESC
  type = map(object({
    json         = string
    name         = optional(string)
    display_name = optional(string)
    tags         = optional(map(string), {})
    timeouts = optional(object({
      create = optional(string)
      read   = optional(string)
      update = optional(string)
      delete = optional(string)
    }), {})
  }))
  default  = {}
  nullable = false

  validation {
    condition     = alltrue([for k, d in var.dashboards : can(regex("^[A-Za-z0-9-]{3,64}$", coalesce(d.name, k)))])
    error_message = "Each dashboard name (name, or the key when name is unset) must be 3 to 64 letters, digits and hyphens."
  }

  validation {
    condition     = length(distinct([for k, d in var.dashboards : lower(coalesce(d.name, k))])) == length(var.dashboards)
    error_message = "Two dashboards resolve to the same name (Azure resource names are not case-sensitive). Set name on one of them."
  }

  validation {
    condition     = alltrue([for d in values(var.dashboards) : can(jsondecode(d.json))])
    error_message = "Each dashboard's json must be valid JSON. Pass the file with file() or templatefile(), or build it with jsonencode()."
  }

  validation {
    condition     = alltrue([for d in values(var.dashboards) : length(merge(var.tags, d.tags, { "hidden-title" = "" })) <= 50])
    error_message = "A dashboard can carry at most 50 tags, Azure's limit, counting the module's tags, its own and hidden-title."
  }

  validation {
    condition     = alltrue([for d in values(var.dashboards) : d.display_name == null || (length(trimspace(coalesce(d.display_name, " "))) > 0 && length(coalesce(d.display_name, " ")) <= 256)])
    error_message = "display_name must not be blank and must be at most 256 characters, the limit for a tag value."
  }
}

variable "location" {
  description = "Azure region for the dashboards. Display names such as \"UK South\" are accepted too."
  type        = string

  validation {
    condition     = length(trimspace(var.location)) > 0
    error_message = "location must not be empty."
  }
}

variable "resource_group_id" {
  description = "Resource id of the resource group to create the dashboards in. The name and subscription are parsed from it (pass the rg module's ids output)."
  type        = string

  validation {
    condition     = can(regex("^/subscriptions/[^/]+/resourceGroups/[^/]+$", var.resource_group_id))
    error_message = "resource_group_id must be a resource group id of the form /subscriptions/<sub>/resourceGroups/<name>."
  }
}

variable "retry_error_message_regex" {
  description = "Regular expressions azapi retries on when a dashboard call fails, on top of its own retries for throttling and transient errors. Null (the default) adds none."
  type        = list(string)
  default     = null
}

variable "schema_validation_enabled" {
  description = <<DESC
Validate each dashboard against the schema embedded in the azapi provider at plan. Off by default,
because that schema describes only the Markdown tile: any other tile type (a metrics chart, a
resource tile, a log query) fails validation. It also checks names against the API spec's
^[a-zA-Z0-9-]{3,24}$, which the 36-character GUIDs the portal names dashboards with do not match,
and it holds Markdown tiles to the shape of dashboard_api_version (see the README). Turn it on only
for dashboards made of Markdown tiles alone.
DESC
  type        = bool
  default     = false
  nullable    = false
}

variable "tags" {
  description = "Tags applied to every dashboard. Each dashboard's own tags are merged over these, and the hidden-title tag over both."
  type        = map(string)
  default     = {}
  nullable    = false
}
