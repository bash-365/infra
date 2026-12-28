# The static-site interface (modules/README.md): name, env, tier and tags are
# the same on every provider. resource_group_name and location are where it is
# placed on Azure.

variable "name" {
  description = "The site's short name. The app is named swa-<name>-<env>."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{0,30}[a-z0-9]$", var.name))
    error_message = "name is 2 to 32 lowercase letters, digits and hyphens."
  }
}

variable "env" {
  description = "The environment: the env tag's value, and the app name's suffix."
  type        = string

  validation {
    condition     = contains(["dev", "prod"], var.env)
    error_message = "env is dev or prod."
  }
}

variable "tier" {
  description = "free or standard. Free carries two custom domains and three preview environments; standard adds more of both, private endpoints and an SLA, and is billed."
  type        = string
  default     = "free"

  validation {
    condition     = contains(["free", "standard"], var.tier)
    error_message = "tier is free or standard."
  }
}

variable "preview_environments_enabled" {
  description = "Whether the app takes named staging and preview environments besides production."
  type        = bool
  default     = true
}

variable "tags" {
  description = "Tags for the app: the four every resource carries (project, env, managed-by, source) and any more."
  type        = map(string)

  validation {
    condition     = alltrue([for k in ["project", "env", "managed-by", "source"] : contains(keys(var.tags), k)])
    error_message = "tags carries project, env, managed-by and source."
  }
}

variable "resource_group_name" {
  description = "The resource group the app goes in. azure/foundation owns every resource group."
  type        = string
}

variable "location" {
  description = "The Azure region: one Static Web Apps offers."
  type        = string
}
