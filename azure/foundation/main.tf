locals {
  # The four tags every resource carries (bamr87/bamr87 ADR 0018 and
  # constitution § 32.3). `component` says which part of the platform it is.
  tags = {
    project    = "bash365"
    env        = "prod"
    managed-by = "opentofu"
    source     = "bash-365/infra azure/foundation"
  }

  # One resource group per workload, and each deploy identity holds roles on
  # its own group only. An environment root (azure/prod) places resources in
  # these groups and never creates one.
  workloads = {
    # bash-365.com: its Static Web App. Created by that repo's
    # infra/azure/bootstrap.sh and adopted here (imports.tf).
    web = {
      resource_group = "rg-bash365-prod"
    }
  }
}

data "azurerm_client_config" "current" {}

resource "azurerm_resource_group" "workload" {
  for_each = local.workloads

  name     = each.value.resource_group
  location = var.location
  tags     = merge(local.tags, { component = each.key })

  lifecycle {
    prevent_destroy = true
  }
}
