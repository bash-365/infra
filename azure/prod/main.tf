locals {
  env = "prod"

  # The four tags every resource carries (bamr87/bamr87 ADR 0018 and
  # constitution § 32.3).
  tags = {
    project    = "bash365"
    env        = local.env
    managed-by = "opentofu"
    source     = "bash-365/infra azure/prod"
  }
}

# bash-365.com: the Jekyll site and its chat API (bash-365/bash-365.com).
# That repo's azure-swa.yml deploys the content and sets the app settings; this
# declares the app it deploys into. Its custom domains are not declared yet
# (README, "Not yet managed").
module "web" {
  source = "../../modules/static-site/azure"

  name = "bash365"
  env  = local.env
  tier = "free"
  tags = merge(local.tags, { component = "web" })

  # azure/foundation owns the group (local.workloads.web).
  resource_group_name = "rg-bash365-prod"
  location            = "westus2"
}
