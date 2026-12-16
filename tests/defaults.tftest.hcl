# Plan-time tests with a mocked azapi provider: no cloud, no credentials, nothing deployed.
#   terraform init -backend=false && terraform test
#
# They pin the pass-ids interface, the api-version variable, how each form of dashboard JSON becomes
# the request body, the display name and tags, and every validation, the
# precondition and the check. azapi's embedded schema validation runs even with a mocked provider,
# which is how schema_validation_enabled is tested.

mock_provider "azapi" {
  # The ids output is read in assertions. Supplying the mocked id during plan makes it known there.
  override_during = plan

  mock_resource "azapi_resource" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.Portal/dashboards/dash-ldo-uks-tst-001"
    }
  }
}

variables {
  resource_group_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001"
  location          = "uksouth"
  tags              = { environment = "tst" }
  dashboards = {
    operations = {
      json = file("tests/fixtures/export.json")
    }
  }
}

# --- pass-ids and the resource ------------------------------------------------------------------

run "follows_the_pass_ids_standard" {
  command = plan

  assert {
    condition     = azapi_resource.this["operations"].parent_id == var.resource_group_id
    error_message = "Dashboards are created in the resource group passed by id."
  }

  assert {
    condition     = azapi_resource.this["operations"].location == "uksouth"
    error_message = "Dashboards take the module's location."
  }

  assert {
    condition     = azapi_resource.this["operations"].type == "Microsoft.Portal/dashboards@2025-04-01-preview"
    error_message = "The default api-version is 2025-04-01-preview, the newest the resource provider offers."
  }

  assert {
    condition     = azapi_resource.this["operations"].schema_validation_enabled == false
    error_message = "azapi's schema validation is off by default, since its schema knows only the Markdown tile."
  }

  assert {
    condition     = azapi_resource.this["operations"].retry == null
    error_message = "No extra retries by default."
  }
}

run "location_display_names_are_normalised" {
  command = plan

  variables {
    location = "UK South"
  }

  assert {
    condition     = azapi_resource.this["operations"].location == "uksouth"
    error_message = "A display-name location is sent in ARM's form."
  }
}

run "api_version_and_retries_come_from_variables" {
  command = plan

  variables {
    dashboard_api_version     = "2022-12-01-preview"
    retry_error_message_regex = ["(?i)conflict"]
  }

  assert {
    condition     = azapi_resource.this["operations"].type == "Microsoft.Portal/dashboards@2022-12-01-preview"
    error_message = "dashboard_api_version sets the api-version."
  }

  assert {
    condition     = azapi_resource.this["operations"].retry.error_message_regex == tolist(["(?i)conflict"])
    error_message = "retry_error_message_regex is passed to azapi's retry."
  }
}

# --- names, titles and tags -----------------------------------------------------------------------

run "export_wrapper_is_dropped_and_hidden_title_kept" {
  command = plan

  assert {
    condition     = keys(azapi_resource.this["operations"].body) == ["properties"]
    error_message = "Only properties are sent; the export's name, type, location, tags and apiVersion are not."
  }

  assert {
    condition     = keys(azapi_resource.this["operations"].body.properties) == ["lenses", "metadata"]
    error_message = "The export's lenses and metadata are sent."
  }

  assert {
    condition     = azapi_resource.this["operations"].body.properties.lenses[0].parts[1].metadata.type == "Extension/Microsoft_Azure_Monitoring/PartType/MetricsChartPart"
    error_message = "Tiles are sent as exported."
  }

  assert {
    condition     = azapi_resource.this["operations"].body.properties.lenses[0].parts[0].metadata.settings.content.settings.content == "## Operations\nRunbooks and contacts."
    error_message = "Markdown tiles are sent in the shape they were given."
  }

  assert {
    condition     = azapi_resource.this["operations"].name == "operations"
    error_message = "The resource name defaults to the key."
  }

  assert {
    condition     = azapi_resource.this["operations"].tags == tomap({ environment = "tst", "hidden-title" = "Operations overview" })
    error_message = "Tags are the module's plus the export's hidden-title; the export's other tags are ignored."
  }

  assert {
    condition     = output.display_names["operations"] == "Operations overview"
    error_message = "display_names reports the hidden-title."
  }
}

run "name_display_name_and_tags_can_be_set" {
  command = plan

  variables {
    tags = { environment = "tst", owner = "platform" }
    dashboards = {
      operations = {
        json         = file("tests/fixtures/export.json")
        name         = "3a4e6c1b-0f6d-4c8e-9a7b-2d5f1e8c9b0a"
        display_name = " Platform operations "
        tags         = { owner = "operations", "hidden-title" = "ignored" }
      }
    }
  }

  assert {
    condition     = azapi_resource.this["operations"].name == "3a4e6c1b-0f6d-4c8e-9a7b-2d5f1e8c9b0a"
    error_message = "name sets the resource name, and a GUID like the portal's is accepted."
  }

  assert {
    condition     = azapi_resource.this["operations"].tags == tomap({ environment = "tst", owner = "operations", "hidden-title" = "Platform operations" })
    error_message = "A dashboard's tags merge over the module's, and display_name, trimmed, wins over any hidden-title tag."
  }
}

run "display_name_falls_back_to_the_key" {
  command = plan

  variables {
    dashboards = {
      estate = { json = file("tests/fixtures/legacy-map.json") }
    }
  }

  assert {
    condition     = azapi_resource.this["estate"].tags["hidden-title"] == "estate"
    error_message = "With no display_name and no hidden-title in the JSON, the key is the title."
  }
}

# --- the forms of JSON accepted -------------------------------------------------------------------

run "legacy_keyed_lenses_and_parts_become_arrays_in_numeric_order" {
  command = plan

  variables {
    dashboards = {
      estate = { json = file("tests/fixtures/legacy-map.json") }
    }
  }

  assert {
    condition     = [for l in azapi_resource.this["estate"].body.properties.lenses : l.order] == [0, 2, 10]
    error_message = "Lenses keyed \"0\", \"2\", \"10\" become an array in numeric key order."
  }

  assert {
    condition     = [for p in azapi_resource.this["estate"].body.properties.lenses[0].parts : p.position.y] == [0, 2, 10]
    error_message = "Parts keyed \"0\", \"2\", \"10\" become an array in numeric key order."
  }

  assert {
    condition     = length(azapi_resource.this["estate"].body.properties.lenses[1].parts) == 0
    error_message = "An empty keyed parts object becomes an empty array."
  }

  assert {
    condition     = azapi_resource.this["estate"].body.properties.metadata.model.timeRange.value.relative.duration == 24
    error_message = "A bare properties object's metadata is kept."
  }
}

run "arm_get_output_is_accepted" {
  command = plan

  variables {
    dashboards = {
      estate = { json = file("tests/fixtures/arm-get.json") }
    }
  }

  assert {
    condition     = !contains(keys(azapi_resource.this["estate"].body.properties), "provisioningState")
    error_message = "The read-only provisioningState from an ARM GET is not sent."
  }

  assert {
    condition     = azapi_resource.this["estate"].tags["hidden-title"] == "Shared estate"
    error_message = "The hidden-title from the JSON is trimmed."
  }

  assert {
    condition     = azapi_resource.this["estate"].name == "estate"
    error_message = "The JSON's own resource name is not used; the key is."
  }
}

run "hcl_built_with_jsonencode" {
  command = plan

  variables {
    dashboards = {
      hcl = {
        json = jsonencode({
          lenses = [{
            order = 0
            parts = [{
              position = { x = 0, y = 0, colSpan = 4, rowSpan = 2 }
              metadata = {
                inputs   = []
                type     = "Extension/HubsExtension/PartType/MarkdownPart"
                settings = { content = { content = "## Built in HCL", title = "", subtitle = "", markdownSource = 1 } }
              }
            }]
          }]
          metadata = {}
        })
      }
    }
  }

  assert {
    condition     = azapi_resource.this["hcl"].body.properties.lenses[0].parts[0].metadata.settings.content.content == "## Built in HCL"
    error_message = "A dashboard built with jsonencode() is sent as built."
  }
}

run "templatefile_fills_resource_ids" {
  command = plan

  variables {
    dashboards = {
      vault = {
        json = templatefile("tests/fixtures/template.json.tftpl", {
          resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.KeyVault/vaults/kv-ldo-uks-tst-001"
        })
      }
    }
  }

  assert {
    condition     = endswith(azapi_resource.this["vault"].body.properties.lenses[0].parts[0].metadata.inputs[0].value.id, "/vaults/kv-ldo-uks-tst-001")
    error_message = "templatefile() output is sent with the ids filled in."
  }
}

run "many_dashboards" {
  command = plan

  variables {
    dashboards = {
      operations = { json = file("tests/fixtures/export.json") }
      estate     = { json = file("tests/fixtures/legacy-map.json"), name = "dash-ldo-uks-tst-estate" }
    }
  }

  assert {
    condition     = output.names == { operations = "operations", estate = "dash-ldo-uks-tst-estate" }
    error_message = "names maps each key to its resource name."
  }

  assert {
    condition     = length(output.ids) == 2 && alltrue([for id in values(output.ids) : startswith(id, "/subscriptions/")])
    error_message = "ids maps each key to its resource id."
  }

  assert {
    condition     = output.tags["estate"]["hidden-title"] == "estate"
    error_message = "tags reports each dashboard's tags."
  }
}

run "no_dashboards_creates_nothing" {
  command = plan

  variables {
    dashboards = {}
  }

  assert {
    condition     = length(azapi_resource.this) == 0 && length(output.ids) == 0
    error_message = "An empty map creates nothing."
  }
}

# --- schema_validation_enabled ----------------------------------------------------------------------

run "schema_validation_passes_a_markdown_only_dashboard" {
  command = plan

  variables {
    schema_validation_enabled = true
    dashboards = {
      notes = { json = file("tests/fixtures/markdown-2025.json"), name = "dash-ldo-tst-notes" }
    }
  }

  assert {
    condition     = azapi_resource.this["notes"].schema_validation_enabled == true
    error_message = "schema_validation_enabled is passed to azapi."
  }
}

run "timeouts_are_passed_through" {
  command = plan

  variables {
    dashboards = {
      operations = {
        json     = file("tests/fixtures/export.json")
        timeouts = { create = "10m", delete = "5m" }
      }
    }
  }

  assert {
    condition     = azapi_resource.this["operations"].timeouts.create == "10m" && azapi_resource.this["operations"].timeouts.delete == "5m" && azapi_resource.this["operations"].timeouts.read == null
    error_message = "Set timeouts are passed to azapi and unset ones stay null."
  }
}

# --- validations ------------------------------------------------------------------------------------

run "rejects_a_bad_resource_group_id" {
  command = plan

  variables {
    resource_group_id = "rg-ldo-uks-tst-001"
  }

  expect_failures = [var.resource_group_id]
}

run "rejects_a_bad_api_version" {
  command = plan

  variables {
    dashboard_api_version = "latest"
  }

  expect_failures = [var.dashboard_api_version]
}

run "rejects_an_empty_location" {
  command = plan

  variables {
    location = " "
  }

  expect_failures = [var.location]
}

run "rejects_a_name_with_underscores" {
  command = plan

  variables {
    dashboards = {
      ops_board = { json = file("tests/fixtures/export.json") }
    }
  }

  expect_failures = [var.dashboards]
}

run "rejects_a_name_that_is_too_long" {
  command = plan

  variables {
    dashboards = {
      operations = { json = file("tests/fixtures/export.json"), name = "a234567890123456789012345678901234567890123456789012345678901234x" }
    }
  }

  expect_failures = [var.dashboards]
}

run "rejects_two_dashboards_with_one_name" {
  command = plan

  variables {
    dashboards = {
      operations = { json = file("tests/fixtures/export.json") }
      other      = { json = file("tests/fixtures/export.json"), name = "Operations" }
    }
  }

  expect_failures = [var.dashboards]
}

run "rejects_more_than_50_tags" {
  command = plan

  variables {
    tags = { for i in range(40) : "module-${i}" => "x" }
    dashboards = {
      operations = { json = file("tests/fixtures/export.json"), tags = { for i in range(10) : "own-${i}" => "x" } }
    }
  }

  expect_failures = [var.dashboards]
}

run "accepts_exactly_50_tags" {
  command = plan

  variables {
    tags = { for i in range(40) : "module-${i}" => "x" }
    dashboards = {
      operations = { json = file("tests/fixtures/export.json"), tags = { for i in range(9) : "own-${i}" => "x" } }
    }
  }

  assert {
    condition     = length(azapi_resource.this["operations"].tags) == 50
    error_message = "49 tags plus hidden-title is within the limit."
  }
}

run "rejects_invalid_json" {
  command = plan

  variables {
    dashboards = {
      operations = { json = "{ \"lenses\": [" }
    }
  }

  expect_failures = [var.dashboards]
}

run "rejects_a_blank_display_name" {
  command = plan

  variables {
    dashboards = {
      operations = { json = file("tests/fixtures/export.json"), display_name = "  " }
    }
  }

  expect_failures = [var.dashboards]
}

run "rejects_a_display_name_over_256_characters" {
  command = plan

  variables {
    dashboards = {
      operations = { json = file("tests/fixtures/export.json"), display_name = join("", [for i in range(257) : "a"]) }
    }
  }

  expect_failures = [var.dashboards]
}

# --- the precondition -------------------------------------------------------------------------------

run "refuses_an_arm_template" {
  command = plan

  variables {
    dashboards = {
      operations = { json = file("tests/fixtures/arm-template.json") }
    }
  }

  expect_failures = [azapi_resource.this]

  assert {
    condition     = startswith(local.problems["operations"][0], "it is an ARM deployment template")
    error_message = "The refusal names the problem."
  }
}

run "refuses_a_workbook" {
  command = plan

  variables {
    dashboards = {
      operations = { json = file("tests/fixtures/workbook.json") }
    }
  }

  expect_failures = [azapi_resource.this]

  assert {
    condition     = startswith(local.problems["operations"][0], "it is an Azure Monitor workbook")
    error_message = "The refusal names the problem."
  }
}

run "refuses_json_that_is_not_an_object" {
  command = plan

  variables {
    dashboards = {
      operations = { json = "[]" }
    }
  }

  expect_failures = [azapi_resource.this]

  assert {
    condition     = startswith(local.problems["operations"][0], "it must be a JSON object")
    error_message = "The refusal names the problem."
  }
}

run "refuses_json_without_lenses" {
  command = plan

  variables {
    dashboards = {
      operations = { json = jsonencode({ properties = { metadata = {} } }) }
    }
  }

  expect_failures = [azapi_resource.this]

  assert {
    condition     = startswith(local.problems["operations"][0], "no lenses found")
    error_message = "The refusal names the problem."
  }
}

run "refuses_lenses_keyed_by_names" {
  command = plan

  variables {
    dashboards = {
      operations = { json = jsonencode({ lenses = { first = { order = 0, parts = [] } } }) }
    }
  }

  expect_failures = [azapi_resource.this]

  assert {
    condition     = startswith(local.problems["operations"][0], "lenses must be an array")
    error_message = "The refusal names the problem."
  }
}

run "refuses_a_lens_without_an_order" {
  command = plan

  variables {
    dashboards = {
      operations = { json = jsonencode({ lenses = [{ parts = [] }] }) }
    }
  }

  expect_failures = [azapi_resource.this]

  assert {
    condition     = startswith(local.problems["operations"][0], "every lens needs a numeric order")
    error_message = "The refusal names the problem."
  }
}

run "refuses_a_part_without_a_position" {
  command = plan

  variables {
    dashboards = {
      operations = { json = file("tests/fixtures/no-position.json") }
    }
  }

  expect_failures = [azapi_resource.this]

  assert {
    condition     = startswith(local.problems["operations"][0], "every part needs a position")
    error_message = "The refusal names the problem."
  }
}

run "names_the_problem" {
  command = plan

  variables {
    dashboards = {
      valid     = { json = file("tests/fixtures/export.json") }
      workbook  = { json = file("tests/fixtures/workbook.json") }
      template  = { json = file("tests/fixtures/arm-template.json") }
      positions = { json = file("tests/fixtures/no-position.json") }
    }
  }

  expect_failures = [azapi_resource.this]

  assert {
    condition     = length(local.problems["valid"]) == 0 && startswith(local.problems["workbook"][0], "it is an Azure Monitor workbook") && startswith(local.problems["template"][0], "it is an ARM deployment template") && startswith(local.problems["positions"][0], "every part needs a position")
    error_message = "Each refused dashboard names its own problem."
  }
}

# --- the check --------------------------------------------------------------------------------------

run "warns_when_two_dashboards_share_a_display_name" {
  command = plan

  variables {
    dashboards = {
      operations = { json = file("tests/fixtures/export.json"), display_name = "Operations" }
      estate     = { json = file("tests/fixtures/legacy-map.json"), display_name = " operations " }
      metrics    = { json = file("tests/fixtures/legacy-map.json"), display_name = "Metrics" }
    }
  }

  expect_failures = [check.distinct_display_names]

  assert {
    condition     = length(local.repeated_display_names) == 1
    error_message = "Titles are compared trimmed and without case, and each repeated title is reported once."
  }
}

run "titles_from_the_json_are_not_compared" {
  command = plan

  variables {
    dashboards = {
      operations = { json = file("tests/fixtures/export.json") }
      copy       = { json = file("tests/fixtures/export.json") }
    }
  }

  assert {
    condition     = length(local.repeated_display_names) == 0
    error_message = "Only explicit display_name values are compared, so the check never depends on the JSON."
  }
}
