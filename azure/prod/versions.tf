# Production's workloads on Azure: one state for the provider and the
# environment (constitution § 32.3). CI plans this root on every pull request;
# the Apply workflow applies it once the maintainer approves.

terraform {
  required_version = "~> 1.13"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 5.16"
    }
  }

  # Created by azure/foundation (state.tf). Entra ID auth only.
  backend "azurerm" {
    storage_account_name = "stbash365tfstate"
    container_name       = "tfstate-workloads"
    key                  = "azure/prod.tfstate"
    use_azuread_auth     = true
  }
}

provider "azurerm" {
  subscription_id = var.subscription_id

  # The CI identities hold roles on resource groups only and cannot register a
  # resource provider; azure/foundation registers what is needed.
  resource_provider_registrations = "none"

  features {}
}
