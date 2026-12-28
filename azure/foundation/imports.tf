# Adoption: what bash-365.com's infra/azure/bootstrap.sh made by hand joins
# state on the first apply instead of being created a second time.
#
# scripts/adopt-ids.sh looks up each object's ID and writes
# adopt.auto.tfvars.json; an object it does not find is created instead. Each
# block does nothing once its object is in state, and this file and var.adopt
# are deleted after the first apply (docs/runbooks/first-apply.md).
#
# A missed Azure resource fails safe: azurerm refuses to create one that
# exists. A missed Entra app does not (names are not unique), which is why
# var.adopt has no default.

import {
  for_each = var.adopt.site_resource_group_id == null ? {} : { rg = var.adopt.site_resource_group_id }

  to = azurerm_resource_group.workload["web"]
  id = each.value
}

import {
  for_each = var.adopt.site_application_object_id == null ? {} : { app = var.adopt.site_application_object_id }

  to = module.site_deployer.azuread_application_registration.this
  id = "/applications/${each.value}"
}

import {
  for_each = var.adopt.site_service_principal_object_id == null ? {} : { sp = var.adopt.site_service_principal_object_id }

  to = module.site_deployer.azuread_service_principal.this
  id = "/servicePrincipals/${each.value}"
}

# Only the credentials declared in identities.tf. Any other credential on the
# app (one left by an earlier repo, say) stays as it is, unmanaged; the script
# lists them.
import {
  for_each = var.adopt.site_application_object_id == null ? {} : {
    for name, id in var.adopt.site_credential_ids : name => id
    if contains(keys(local.site_credentials), name)
  }

  to = module.site_deployer.azuread_application_federated_identity_credential.this[each.key]
  id = "${var.adopt.site_application_object_id}/federatedIdentityCredential/${each.value}"
}

import {
  for_each = var.adopt.site_role_assignment_id == null ? {} : { role = var.adopt.site_role_assignment_id }

  to = azurerm_role_assignment.site_deployer
  id = each.value
}
