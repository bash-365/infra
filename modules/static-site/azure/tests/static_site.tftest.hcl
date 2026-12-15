# Offline: the provider is mocked (checks.yml runs this in CI).

mock_provider "azurerm" {}

variables {
  name                = "example"
  env                 = "prod"
  resource_group_name = "rg-example"
  location            = "westus2"
  tags = {
    project    = "example"
    env        = "prod"
    managed-by = "opentofu"
    source     = "bash-365/infra tests"
  }
}

run "names_the_app_from_name_and_env" {
  command = plan

  assert {
    condition     = azurerm_static_web_app.this.name == "swa-example-prod"
    error_message = "The app is named swa-<name>-<env>."
  }

  assert {
    condition     = azurerm_static_web_app.this.sku_tier == "Free" && azurerm_static_web_app.this.sku_size == "Free"
    error_message = "tier defaults to free."
  }

  assert {
    condition     = azurerm_static_web_app.this.preview_environments_enabled
    error_message = "Preview environments are on by default: a staging environment needs them."
  }
}

run "standard_tier_maps_to_the_standard_sku" {
  command = plan

  variables {
    tier = "standard"
  }

  assert {
    condition     = azurerm_static_web_app.this.sku_tier == "Standard" && azurerm_static_web_app.this.sku_size == "Standard"
    error_message = "tier standard is the Standard SKU."
  }
}

run "refuses_tags_without_the_four" {
  command = plan

  variables {
    tags = { project = "example" }
  }

  expect_failures = [var.tags]
}
