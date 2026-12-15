output "web" {
  description = "bash-365.com's Static Web App: what its deploy workflow targets."
  value = {
    name             = module.web.name
    resource_group   = "rg-bash365-prod"
    default_hostname = module.web.default_hostname
  }
}
