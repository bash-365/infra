# What is never allowed, and who pays (the cloud charter's other two
# questions). The tags in main.tf are the cost centers; these are the controls.

# A budget alert for the provider that bills (constitution § 32.3): an email at
# 50 and 90 percent of actual spend, and when the month is forecast to pass
# 100 percent.
resource "azurerm_consumption_budget_subscription" "monthly" {
  name            = "budget-bash365-monthly"
  subscription_id = "/subscriptions/${var.subscription_id}"

  amount     = var.budget.amount
  time_grain = "Monthly"

  time_period {
    # The first of the month the budget is created in. Azure fixes it then,
    # so a later plan ignores it rather than move it every month.
    start_date = formatdate("YYYY-MM-01'T'00:00:00Z", plantimestamp())
  }

  notification {
    threshold      = 50
    operator       = "GreaterThanOrEqualTo"
    threshold_type = "Actual"
    contact_emails = var.budget.contact_emails
  }

  notification {
    threshold      = 90
    operator       = "GreaterThanOrEqualTo"
    threshold_type = "Actual"
    contact_emails = var.budget.contact_emails
  }

  notification {
    threshold      = 100
    operator       = "GreaterThanOrEqualTo"
    threshold_type = "Forecasted"
    contact_emails = var.budget.contact_emails
  }

  lifecycle {
    ignore_changes = [time_period]
  }
}

# Data stays in the regions chosen for it. Report-only until its compliance
# report is clean (var.enforce_allowed_locations), because a deny would stop a
# deploy into a region nobody has reviewed yet.
data "azurerm_policy_definition" "allowed_locations" {
  display_name = "Allowed locations"
}

resource "azurerm_subscription_policy_assignment" "allowed_locations" {
  name                 = "bash365-allowed-locations"
  display_name         = "bash-365: allowed locations"
  description          = "Resources go only to the regions bash-365/infra allows. Managed by bash-365/infra azure/foundation."
  subscription_id      = "/subscriptions/${var.subscription_id}"
  policy_definition_id = data.azurerm_policy_definition.allowed_locations.id
  enforce              = var.enforce_allowed_locations

  parameters = jsonencode({
    listOfAllowedLocations = { value = var.allowed_locations }
  })
}
