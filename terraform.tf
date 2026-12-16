terraform {
  required_version = ">= 1.17.0, < 2.0.0"

  required_providers {
    # 2.6.1 fixes the default retry regression in 2.6.0. Its embedded schema already knows the default
    # dashboard_api_version, so schema_validation_enabled = true works on it; the tests are run
    # against exactly this version to prove it.
    azapi = {
      source  = "Azure/azapi"
      version = ">= 2.6.1, < 3.0.0"
    }
  }
}
