# None of these is a secret. The workflows keep them as Actions secrets anyway,
# so GitHub masks them in this public repository's logs
# (docs/runbooks/first-apply.md, step 4).

output "github_actions" {
  description = "What each repository's workflows sign in with."
  value = {
    tenant_id             = data.azurerm_client_config.current.tenant_id
    infra_plan_client_id  = module.infra_planner.client_id
    infra_apply_client_id = module.infra_applier.client_id
    site_deploy_client_id = module.site_deployer.client_id
  }
}

output "state" {
  description = "Where the roots keep their state; each backend block names the same."
  value = {
    storage_account = azurerm_storage_account.state.name
    containers      = sort(keys(azurerm_storage_container.state))
  }
}

output "workload_resource_groups" {
  description = "The resource group of each workload, for an environment root to place resources in."
  value       = { for k, rg in azurerm_resource_group.workload : k => rg.name }
}
