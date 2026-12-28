# Committed values are in terraform.tfvars. What identifies the account, a
# person or a mailbox is not committed: it comes from operator.auto.tfvars
# (gitignored; operator.auto.tfvars.example shows its shape) or TF_VAR_*.

variable "subscription_id" {
  description = "The Azure subscription the platform lives in. Not committed: the repo is public."
  type        = string

  validation {
    condition     = can(regex("^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$", var.subscription_id))
    error_message = "subscription_id is a subscription GUID."
  }
}

variable "location" {
  description = "Where new resources go. westus2 offers Static Web Apps, is the closest to Denver, and is where bash-365.com's app already runs."
  type        = string
  default     = "westus2"
}

variable "operator_object_ids" {
  description = "The Entra object IDs of the people who run OpenTofu from a workstation. Each gets read and write on both state containers: Owner alone grants no blob access through Entra ID."
  type        = set(string)

  validation {
    condition     = length(var.operator_object_ids) > 0
    error_message = "At least one operator: with none, nobody can read this root's state after it moves into Azure."
  }
}

variable "budget" {
  description = "The subscription's monthly budget, in the billing currency, and who is told at 50, 90 and 100 percent. An alert, never a cap: Azure does not stop spending at a budget."
  type = object({
    amount         = number
    contact_emails = list(string)
  })

  validation {
    condition     = var.budget.amount > 0 && length(var.budget.contact_emails) > 0
    error_message = "budget needs an amount above zero and at least one contact: an alert nobody receives is decoration."
  }
}

variable "allowed_locations" {
  description = "The regions the allowed-locations policy permits. The built-in policy always allows resources whose location is global."
  type        = list(string)
  default     = ["westus2"]
}

variable "enforce_allowed_locations" {
  description = "false: the allowed-locations policy reports non-compliant resources and denies nothing. Turn it on once its compliance report is clean."
  type        = bool
  default     = false
}

variable "github_oidc_subject_prefixes" {
  description = <<-EOT
    Each GitHub repository's OIDC subject prefix, exactly as GitHub issues it. A repository
    with immutable subjects sends repo:<owner>@<owner id>/<repo>@<repo id>, so read it from
    GitHub rather than writing it by hand:
      gh api repos/<owner>/<repo>/actions/oidc/customization/sub --jq .sub_claim_prefix
  EOT
  type        = map(string)

  validation {
    condition = alltrue([
      for p in values(var.github_oidc_subject_prefixes) : can(regex("^repo:[^:<> ]+$", p))
    ])
    error_message = "Each prefix is repo:<owner>/<repo>, or its immutable form repo:<owner>@<id>/<repo>@<id>, with no placeholder left in it."
  }
}

variable "adopt" {
  description = <<-EOT
    The IDs of objects that exist already, so the first apply imports them instead of creating
    duplicates (imports.tf). scripts/adopt-ids.sh looks them up and writes them to
    adopt.auto.tfvars.json (gitignored). Required on purpose: an Entra app is not unique by
    name, and creating sp-bash365-swa-github again would leave bash-365.com's deploys signing
    in to the old one. For a tenant that has none of them, pass adopt = {}.
  EOT
  type = object({
    site_resource_group_id           = optional(string)
    site_application_object_id       = optional(string)
    site_service_principal_object_id = optional(string)
    site_credential_ids              = optional(map(string), {})
    site_role_assignment_id          = optional(string)
  })
}
