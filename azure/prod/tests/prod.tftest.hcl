# Offline: the provider is mocked, so this plans without Azure credentials and
# runs in CI (checks.yml). The module's own behaviour is tested in
# modules/static-site/azure/tests.

mock_provider "azurerm" {}

variables {
  subscription_id = "00000000-0000-0000-0000-000000000000"
}

run "the_site_keeps_the_name_bash_365_com_deploys_to" {
  command = plan

  assert {
    condition     = output.web.name == "swa-bash365-prod" && output.web.resource_group == "rg-bash365-prod"
    error_message = "bash-365.com's azure-swa.yml deploys to swa-bash365-prod in rg-bash365-prod."
  }
}
