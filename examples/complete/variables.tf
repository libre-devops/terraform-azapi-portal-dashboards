variable "loc" {
  description = "Outfix: short Azure region code used in resource names (for example uks)."
  type        = string
  default     = "uks"
}

variable "metric_chart" {
  description = "A resource and one of its platform metrics (for example a Key Vault's id and ServiceApiHit) to chart on the metrics dashboard. Null leaves the chart out, so the example creates nothing to monitor."
  type = object({
    resource_id = string
    metric_name = string
  })
  default = null
}

variable "regions" {
  description = "Map of short region codes to Azure region slugs."
  type        = map(string)
  default = {
    uks = "uksouth"
    ukw = "ukwest"
    eus = "eastus"
    euw = "westeurope"
  }
}

variable "short" {
  description = "Infix: short product code used in resource names."
  type        = string
  default     = "ldo"
}
