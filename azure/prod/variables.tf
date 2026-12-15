variable "subscription_id" {
  description = "The Azure subscription the platform lives in. Not committed: TF_VAR_subscription_id, from the AZURE_SUBSCRIPTION_ID secret in CI."
  type        = string

  validation {
    condition     = can(regex("^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$", var.subscription_id))
    error_message = "subscription_id is a subscription GUID."
  }
}
