# The deployment token (`api_key`) is deliberately not an output: a deploy
# workflow reads it at run time with `az staticwebapp secrets list`.

output "id" {
  description = "The app's resource ID."
  value       = azurerm_static_web_app.this.id
}

output "name" {
  description = "The app's resource name."
  value       = azurerm_static_web_app.this.name
}

output "default_hostname" {
  description = "The hostname Azure assigned, before any custom domain."
  value       = azurerm_static_web_app.this.default_host_name
}
