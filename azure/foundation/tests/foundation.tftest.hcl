# Offline: the providers are mocked, so these plan without Azure credentials and
# run in CI (checks.yml). They check this root's own logic: what the inputs
# decide, what is adopted and what is refused.

# The mocks return IDs in the shapes the providers validate at plan time.
mock_provider "azurerm" {
  mock_resource "azurerm_resource_group" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-mock"
    }
  }

  mock_resource "azurerm_storage_account" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-bash365-tfstate/providers/Microsoft.Storage/storageAccounts/stbash365tfstate"
    }
  }

  mock_resource "azurerm_storage_container" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-bash365-tfstate/providers/Microsoft.Storage/storageAccounts/stbash365tfstate/blobServices/default/containers/mock"
    }
  }

  mock_data "azurerm_policy_definition" {
    defaults = {
      id = "/providers/Microsoft.Authorization/policyDefinitions/e56962a6-4747-49cd-b67b-bf8b01975c4c"
    }
  }

  mock_data "azurerm_client_config" {
    defaults = {
      tenant_id = "66666666-6666-6666-6666-666666666666"
    }
  }

  mock_resource "azurerm_role_definition" {
    defaults = {
      role_definition_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/providers/Microsoft.Authorization/roleDefinitions/22222222-2222-2222-2222-222222222222"
    }
  }
}

mock_provider "azuread" {
  mock_resource "azuread_application_registration" {
    defaults = {
      id        = "/applications/33333333-3333-3333-3333-333333333333"
      object_id = "33333333-3333-3333-3333-333333333333"
      client_id = "44444444-4444-4444-4444-444444444444"
    }
  }

  mock_resource "azuread_service_principal" {
    defaults = {
      id        = "/servicePrincipals/55555555-5555-5555-5555-555555555555"
      object_id = "55555555-5555-5555-5555-555555555555"
    }
  }
}

variables {
  subscription_id     = "00000000-0000-0000-0000-000000000000"
  operator_object_ids = ["11111111-1111-1111-1111-111111111111"]
  budget = {
    amount         = 50
    contact_emails = ["ops@example.com"]
  }
  github_oidc_subject_prefixes = {
    "bash-365/bash-365.com" = "repo:bash-365@337864329/bash-365.com@504711227"
    "bash-365/infra"        = "repo:bash-365@337864329/infra@1"
  }
  adopt = {}
}

run "operators_reach_both_state_containers" {
  command = plan

  assert {
    condition     = length(azurerm_role_assignment.operator_state) == 2
    error_message = "One operator gets one role on each of the two state containers."
  }
}

run "the_site_keeps_its_credential_names_and_subjects" {
  command = plan

  assert {
    condition     = module.site_deployer.subjects["bash-365-main"] == "repo:bash-365@337864329/bash-365.com@504711227:ref:refs/heads/main"
    error_message = "bash-365-main trusts bash-365.com's main branch, by its immutable subject."
  }

  assert {
    condition     = module.site_deployer.subjects["bash-365-develop"] == "repo:bash-365@337864329/bash-365.com@504711227:ref:refs/heads/develop"
    error_message = "develop signs in to deploy staging (bash-365.com ADR 0004)."
  }
}

run "the_applier_is_trusted_only_from_the_production_environment" {
  command = plan

  assert {
    condition     = values(module.infra_applier.subjects) == ["repo:bash-365@337864329/infra@1:environment:production"]
    error_message = "Only a job in the production environment may sign in as the apply identity."
  }
}

run "no_ci_identity_is_trusted_from_the_site_repo" {
  command = plan

  assert {
    condition = alltrue([
      for s in concat(values(module.infra_planner.subjects), values(module.infra_applier.subjects)) :
      startswith(s, "repo:bash-365@337864329/infra@1:")
    ])
    error_message = "The plan and apply identities trust bash-365/infra only."
  }
}

run "the_state_account_takes_no_shared_key" {
  command = plan

  assert {
    condition     = azurerm_storage_account.state.shared_access_key_enabled == false
    error_message = "State is reached through Entra ID only."
  }
}

run "a_placeholder_subject_prefix_is_refused" {
  command = plan

  variables {
    github_oidc_subject_prefixes = {
      "bash-365/bash-365.com" = "repo:bash-365@337864329/bash-365.com@504711227"
      "bash-365/infra"        = "repo:bash-365@337864329/infra@<repo id>"
    }
  }

  expect_failures = [var.github_oidc_subject_prefixes]
}

run "a_budget_nobody_receives_is_refused" {
  command = plan

  variables {
    budget = {
      amount         = 50
      contact_emails = []
    }
  }

  expect_failures = [var.budget]
}
