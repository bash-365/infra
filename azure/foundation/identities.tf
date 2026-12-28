# Who may act. Every GitHub workflow signs in through an Entra federated
# credential: no stored secret anywhere. Each identity is trusted from named
# subjects of one repository and holds the narrowest roles at the narrowest
# scope that do its job (the cloud charter's "who may act").
#
#   sp-bash365-swa-github   bash-365.com deploys its site     Contributor on rg-bash365-prod
#   sp-bash365-infra-plan   this repo's Plan workflow         Reader + plan-reader on the workload groups,
#                                                             Blob Data Reader on tfstate-workloads
#   sp-bash365-infra-apply  this repo's Apply workflow,       Contributor on the workload groups,
#                           in the `production` environment   Blob Data Contributor on tfstate-workloads
#
# No CI identity can change an identity, a role or this root's state: those are
# the maintainer's, from a workstation.

locals {
  site_prefix  = var.github_oidc_subject_prefixes["bash-365/bash-365.com"]
  infra_prefix = var.github_oidc_subject_prefixes["bash-365/infra"]

  # Names and descriptions as bash-365.com's infra/azure/bootstrap.sh and
  # docs/branching.md created them: a changed display name replaces the
  # credential.
  site_credentials = {
    "bash-365-main" = {
      subject     = "${local.site_prefix}:ref:refs/heads/main"
      description = "GitHub Actions OIDC for bash-365/bash-365.com"
    }
    # Per-PR preview deploys and their clean-up. bash-365.com#114 (ADR 0004)
    # retires them; drop this credential once it is on main.
    "bash-365-pull-request" = {
      subject     = "${local.site_prefix}:pull_request"
      description = "GitHub Actions OIDC for bash-365/bash-365.com"
    }
    # develop deploys the one staging environment (bash-365.com ADR 0004).
    "bash-365-develop" = {
      subject     = "${local.site_prefix}:ref:refs/heads/develop"
      description = "GitHub Actions OIDC for bash-365/bash-365.com (develop → staging)"
    }
  }

  workload_group_ids = { for k, rg in azurerm_resource_group.workload : k => rg.id }
}

module "site_deployer" {
  source = "../../modules/github-oidc/azure"

  display_name = "sp-bash365-swa-github"
  credentials  = local.site_credentials
}

resource "azurerm_role_assignment" "site_deployer" {
  scope                = azurerm_resource_group.workload["web"].id
  role_definition_name = "Contributor"
  principal_id         = module.site_deployer.principal_id
  principal_type       = "ServicePrincipal"
}

module "infra_planner" {
  source = "../../modules/github-oidc/azure"

  display_name = "sp-bash365-infra-plan"
  credentials = {
    "infra-pull-request" = {
      subject     = "${local.infra_prefix}:pull_request"
      description = "bash-365/infra: plans a pull request"
    }
    "infra-main" = {
      subject     = "${local.infra_prefix}:ref:refs/heads/main"
      description = "bash-365/infra: plans main, for review before an apply and for the weekly drift check"
    }
  }
}

module "infra_applier" {
  source = "../../modules/github-oidc/azure"

  display_name = "sp-bash365-infra-apply"
  credentials = {
    # Only a job in the `production` environment gets this subject, and that
    # environment waits for the maintainer's approval and runs from main only.
    "infra-production" = {
      subject     = "${local.infra_prefix}:environment:production"
      description = "bash-365/infra: applies, after the maintainer approves the production environment"
    }
  }
}

# Reading a Static Web App calls listSecrets and listAppSettings, which Reader
# does not grant (azurerm 5.16 static_web_app r_read.go), so a plan by Reader
# alone fails. This role adds exactly those two actions.
resource "azurerm_role_definition" "plan_reader" {
  name        = "bash365 OpenTofu plan reader"
  scope       = "/subscriptions/${var.subscription_id}"
  description = "What OpenTofu reads while planning that Reader does not grant. Assigned with Reader, to bash-365/infra's plan identity."

  permissions {
    actions = [
      "Microsoft.Web/staticSites/listSecrets/action",
      "Microsoft.Web/staticSites/listAppSettings/action",
    ]
  }

  assignable_scopes = values(local.workload_group_ids)
}

resource "azurerm_role_assignment" "planner_reader" {
  for_each = local.workload_group_ids

  scope                = each.value
  role_definition_name = "Reader"
  principal_id         = module.infra_planner.principal_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_role_assignment" "planner_plan_reader" {
  for_each = local.workload_group_ids

  scope              = each.value
  role_definition_id = azurerm_role_definition.plan_reader.role_definition_resource_id
  principal_id       = module.infra_planner.principal_id
  principal_type     = "ServicePrincipal"
}

# Plans run with -lock=false, so reading the state is enough.
resource "azurerm_role_assignment" "planner_state" {
  scope                = azurerm_storage_container.state["tfstate-workloads"].id
  role_definition_name = "Storage Blob Data Reader"
  principal_id         = module.infra_planner.principal_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_role_assignment" "applier_contributor" {
  for_each = local.workload_group_ids

  scope                = each.value
  role_definition_name = "Contributor"
  principal_id         = module.infra_applier.principal_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_role_assignment" "applier_state" {
  scope                = azurerm_storage_container.state["tfstate-workloads"].id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = module.infra_applier.principal_id
  principal_type       = "ServicePrincipal"
}
