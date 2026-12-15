# Where every root's state lives: one storage account, reached through Entra
# ID only, with two containers so that CI can write the workloads' state and
# cannot touch the foundation's.
#
#   tfstate-foundation   this root           operators only
#   tfstate-workloads    azure/prod, ...     operators, and CI's plan (read)
#                                            and apply (read/write) identities
#
# Versioning and 30-day soft delete keep every earlier state; a delete lock and
# prevent_destroy keep the account. The names are repeated in each root's
# backend block, which cannot read them from here.

resource "azurerm_resource_group" "state" {
  name     = "rg-bash365-tfstate"
  location = var.location
  tags     = merge(local.tags, { component = "tfstate" })

  lifecycle {
    prevent_destroy = true
  }
}

resource "azurerm_storage_account" "state" {
  #checkov:skip=CKV_AZURE_33:No queues; the account holds OpenTofu state blobs only.
  #checkov:skip=CKV_AZURE_59:GitHub-hosted runners reach it over the internet. Access is Entra ID only: shared keys are off and nothing is public.
  #checkov:skip=CKV2_AZURE_1:Microsoft-managed keys. A customer-managed key needs a Key Vault the platform does not have; revisit with ADR 0001 decision 3.
  #checkov:skip=CKV2_AZURE_33:No private endpoint: GitHub-hosted runners could not reach one.
  #checkov:skip=CKV2_AZURE_41:Shared keys are off, so no SAS can be signed with them; there is nothing for an expiry policy to govern.
  name                     = "stbash365tfstate"
  resource_group_name      = azurerm_resource_group.state.name
  location                 = azurerm_resource_group.state.location
  account_kind             = "StorageV2"
  account_tier             = "Standard"
  account_replication_type = "GRS"

  https_traffic_only_enabled        = true
  min_tls_version                   = "TLS1_2"
  shared_access_key_enabled         = false
  default_to_oauth_authentication   = true
  allow_nested_items_to_be_public   = false
  infrastructure_encryption_enabled = true

  blob_properties {
    versioning_enabled = true

    delete_retention_policy {
      days = 30
    }

    container_delete_retention_policy {
      days = 30
    }
  }

  tags = merge(local.tags, { component = "tfstate" })

  lifecycle {
    prevent_destroy = true
  }
}

resource "azurerm_management_lock" "state" {
  name       = "do-not-delete-tfstate"
  scope      = azurerm_storage_account.state.id
  lock_level = "CanNotDelete"
  notes      = "Holds the OpenTofu state of every root in bash-365/infra."
}

resource "azurerm_storage_container" "state" {
  #checkov:skip=CKV2_AZURE_21:Blob read logging needs a Log Analytics workspace the platform does not have yet; reads are by three identities, all known.
  for_each = toset(["tfstate-foundation", "tfstate-workloads"])

  name                  = each.value
  storage_account_id    = azurerm_storage_account.state.id
  container_access_type = "private"

  lifecycle {
    prevent_destroy = true
  }
}

resource "azurerm_role_assignment" "operator_state" {
  for_each = {
    for pair in setproduct(sort(tolist(var.operator_object_ids)), keys(azurerm_storage_container.state)) :
    "${pair[0]}/${pair[1]}" => { principal = pair[0], container = pair[1] }
  }

  scope                = azurerm_storage_container.state[each.value.container].id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = each.value.principal
  principal_type       = "User"
}
