variable "display_name" {
  description = "The Entra app registration's display name. Entra does not require it to be unique, so the caller keeps it so."
  type        = string
}

variable "credentials" {
  description = <<-EOT
    The GitHub subjects that may sign in as this identity, keyed by the credential's
    display name. A new display name replaces the credential, so an adopted one keeps
    the name it was created with. `subject` is the whole `sub` claim GitHub issues, such
    as `<prefix>:ref:refs/heads/main`, `<prefix>:pull_request` or
    `<prefix>:environment:production`.
  EOT
  type = map(object({
    subject     = string
    description = optional(string)
  }))

  validation {
    condition     = length(var.credentials) > 0
    error_message = "An identity with no federated credential cannot be signed in to; declare at least one."
  }

  validation {
    condition     = alltrue([for c in values(var.credentials) : startswith(c.subject, "repo:")])
    error_message = "Every subject starts with repo:, as the sub claim of a GitHub Actions token does."
  }
}
