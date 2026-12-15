# A static site with an optional API on Azure Static Web Apps.
#
# The app is the target a repo deploys into; the content and the app settings
# are that repo's deploy workflow's, not this module's. So `app_settings` is
# ignored: it holds the site's runtime secrets, a workflow sets it on every
# production deploy, and an apply that declared it would replace them.

terraform {
  required_version = ">= 1.8.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 5.0.0"
    }
  }
}

locals {
  sku = { free = "Free", standard = "Standard" }[var.tier]
}

resource "azurerm_static_web_app" "this" {
  name                = "swa-${var.name}-${var.env}"
  resource_group_name = var.resource_group_name
  location            = var.location
  sku_tier            = local.sku
  sku_size            = local.sku

  configuration_file_changes_enabled = true
  preview_environments_enabled       = var.preview_environments_enabled

  tags = var.tags

  lifecycle {
    # Deleting the app loses its default hostname, custom domains and
    # deployment history: a rebuild is a cutover, not an apply.
    prevent_destroy = true

    # app_settings: set by the site's deploy workflow (see above). It is not
    # marked sensitive by the provider, so no plan of this resource may be
    # printed where the public can read it (AGENTS.md).
    # repository_*: written by Azure when a deploy token is used (provider docs).
    ignore_changes = [app_settings, repository_branch, repository_url]
  }
}
