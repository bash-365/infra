# Committed inputs: nothing here identifies the account, a person or a mailbox.
# Those are in operator.auto.tfvars (gitignored).

github_oidc_subject_prefixes = {
  # gh api repos/bash-365/bash-365.com/actions/oidc/customization/sub --jq .sub_claim_prefix
  "bash-365/bash-365.com" = "repo:bash-365@337864329/bash-365.com@504711227"
  # gh api repos/bash-365/infra/actions/oidc/customization/sub --jq .sub_claim_prefix
  # Filled in once the repository exists; the variable's validation refuses the placeholder.
  "bash-365/infra" = "repo:bash-365@337864329/infra@<repo id>"
}
