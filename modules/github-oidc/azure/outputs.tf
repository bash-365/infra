output "client_id" {
  description = "The app's client ID: the `client-id` a workflow signs in with (ARM_CLIENT_ID for OpenTofu)."
  value       = azuread_application_registration.this.client_id
}

output "application_object_id" {
  description = "The app registration's object ID."
  value       = azuread_application_registration.this.object_id
}

output "principal_id" {
  description = "The service principal's object ID: what a role assignment names."
  value       = azuread_service_principal.this.object_id
}

output "subjects" {
  description = "The GitHub subjects trusted to sign in as this identity, by credential name."
  value       = { for name, c in azuread_application_federated_identity_credential.this : name => c.subject }
}
