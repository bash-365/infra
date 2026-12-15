# Adoption: the Static Web App bash-365.com's infra/azure/main.bicep created
# joins state on the first apply. scripts/adopt-ids.sh writes its ID to
# adopt.auto.tfvars.json. Without it the plan wants to create the app, and the
# apply stops there: azurerm refuses to create one that exists.
#
# That first apply runs from a workstation, not CI: an import plan shows every
# attribute, and app_settings (the site's chat credential) is not marked
# sensitive (AGENTS.md). The block does nothing once the app is in state; this
# file and var.adopt are deleted after the first apply
# (docs/runbooks/first-apply.md).

variable "adopt" {
  description = "The ID of the Static Web App to adopt (scripts/adopt-ids.sh). Empty once adopted."
  type = object({
    site_static_web_app_id = optional(string)
  })
  default = {}
}

import {
  for_each = var.adopt.site_static_web_app_id == null ? {} : { swa = var.adopt.site_static_web_app_id }

  to = module.web.azurerm_static_web_app.this
  id = each.value
}
