# A GitHub Actions identity on Azure: an Entra app registration, its service
# principal, and the federated credentials that let named GitHub subjects sign
# in as it. No client secret exists anywhere: a workflow exchanges its OIDC
# token for an Azure token. Roles are granted by the caller, at the narrowest
# scope that does the job.

terraform {
  required_version = ">= 1.8.0"

  required_providers {
    azuread = {
      source  = "hashicorp/azuread"
      version = ">= 3.0.0"
    }
  }
}

resource "azuread_application_registration" "this" {
  display_name = var.display_name
}

resource "azuread_service_principal" "this" {
  client_id = azuread_application_registration.this.client_id
}

resource "azuread_application_federated_identity_credential" "this" {
  #checkov:skip=CKV_AZURE_249:Subjects use GitHub's immutable form repo:<owner>@<id>/<repo>@<id>, which the check's owner/repo regex does not parse. Each names one repository and one branch, pull_request or environment, with no wildcard (azure/foundation/tests).
  for_each = var.credentials

  application_id = azuread_application_registration.this.id
  display_name   = each.key
  description    = each.value.description
  audiences      = ["api://AzureADTokenExchange"]
  issuer         = "https://token.actions.githubusercontent.com"
  subject        = each.value.subject
}
