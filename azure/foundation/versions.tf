# The foundation: what every other root stands on. It holds the identities and
# the role assignments, so the maintainer plans and applies it from a
# workstation, and CI only validates it (docs/adr/0001, decision 2).

terraform {
  required_version = "~> 1.13"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 5.16"
    }
    azuread = {
      source  = "hashicorp/azuread"
      version = "~> 3.10"
    }
  }

  # This root creates the storage account its own state lives in, so its first
  # apply runs on local state and moves here afterwards
  # (docs/runbooks/first-apply.md). The names match state.tf. Entra ID auth
  # only: the account allows no shared keys.
  backend "azurerm" {
    storage_account_name = "stbash365tfstate"
    container_name       = "tfstate-foundation"
    key                  = "azure/foundation.tfstate"
    use_azuread_auth     = true
  }
}

provider "azurerm" {
  subscription_id = var.subscription_id

  # The state account allows no shared keys, so the provider reaches its data
  # plane through Entra ID too.
  storage_use_azuread = true

  # azurerm 5 registers no resource provider by default. These are the ones
  # this root's resources need; the maintainer, as Owner, may register them.
  resource_provider_registrations = "none"
  resource_providers_to_register = [
    "Microsoft.Consumption",
    "Microsoft.PolicyInsights",
    "Microsoft.Storage",
    "Microsoft.Web",
  ]

  features {}
}

provider "azuread" {}
