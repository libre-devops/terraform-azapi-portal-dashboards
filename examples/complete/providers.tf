provider "azurerm" {
  features {}

  # azurerm 5 registers no resource providers by default, and the resource group needs none.
  resource_providers_to_register = []

  storage_use_azuread = true
  use_oidc            = true
}

# azapi creates the dashboards. Microsoft.Portal is registered in every subscription by default.
provider "azapi" {
  use_oidc = true
}
