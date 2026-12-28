# The first apply: building the foundation and adopting what exists

Done once, by the maintainer, from a workstation. It builds the state storage and the CI identities, and it adopts what bash-365.com's `infra/azure/bootstrap.sh` and `main.bicep` made by hand, so the site keeps deploying throughout. Nothing is replaced.

You need OpenTofu (`.opentofu-version`), the Azure CLI, `gh`, and an account that is Owner on the subscription and may create Entra applications. Plans in this procedure show values, among them the site's chat credential: read them in your terminal and paste them nowhere.

## 1. Inputs

```bash
az login
cd azure/foundation
cp operator.auto.tfvars.example operator.auto.tfvars   # gitignored
```

Fill in `operator.auto.tfvars`:

- `subscription_id`: from `az account show --query id -o tsv`.
- `operator_object_ids`: your object ID, from `az ad signed-in-user show --query id -o tsv`.
- `budget`: the monthly amount and who receives the alerts.

Check that `terraform.tfvars` has `bash-365/infra`'s real subject prefix:

```bash
gh api repos/bash-365/infra/actions/oidc/customization/sub --jq .sub_claim_prefix
```

## 2. Look up what exists

```bash
../../scripts/adopt-ids.sh
```

It reads Azure and Entra and changes nothing. It writes `azure/foundation/adopt.auto.tfvars.json` and `azure/prod/adopt.auto.tfvars.json`, then lists what it found. Read that list before going on:

- **Every object found** is imported. An object not found is created.
- **A credential marked "NOT declared"** was left on the app by something else. It stays, unmanaged; delete it in the portal if nothing uses it.
- **More than one app named `sp-bash365-swa-github`** stops the script. Find the one whose client ID is bash-365.com's `AZURE_CLIENT_ID` secret, and write its IDs into the file by hand.

## 3. The foundation, on local state

The foundation creates the storage account its own state moves into, so its first apply runs on local state:

```bash
printf 'terraform {\n  backend "local" {}\n}\n' > backend_override.tf   # gitignored
tofu init
tofu plan -out=tfplan
```

Read the plan. Expect:

- **Imports:** `azurerm_resource_group.workload["web"]`, the site's app registration, its service principal, its `bash-365-main` and `bash-365-pull-request` credentials, and `azurerm_role_assignment.site_deployer`. Also `bash-365-develop`, if docs/branching.md's command was run.
- **In-place updates** to those, at most: the four tags on the resource group, and properties OpenTofu sets that `az` left empty on the app.
- **Creates:** the state resource group, account, lock and containers; `bash-365-develop` if it was not found; the plan and apply identities, the custom role and the role assignments; the budget; and the policy assignment.
- **Nothing destroyed or replaced.** If anything says `destroy` or `must be replaced`, stop: applying it would break bash-365.com's deploys.

```bash
tofu apply tfplan
```

Then move the state into the container it just made. Role assignments take a few minutes to take effect, so if the migration answers 403, wait and run it again.

```bash
rm backend_override.tf
tofu init -migrate-state
tofu plan            # expect: No changes.
rm terraform.tfstate terraform.tfstate.backup tfplan
```

## 4. The secrets the workflows sign in with

```bash
tofu output -json github_actions
```

Set them on bash-365/infra as Actions secrets. They are not secrets, but GitHub masks secrets in this public repository's logs:

```bash
R=bash-365/infra
gh secret set AZURE_TENANT_ID       --repo $R --body "<tenant_id>"
gh secret set AZURE_SUBSCRIPTION_ID --repo $R --body "<subscription_id>"
gh secret set AZURE_PLAN_CLIENT_ID  --repo $R --body "<infra_plan_client_id>"
gh secret set AZURE_APPLY_CLIENT_ID --repo $R --env production --body "<infra_apply_client_id>"
```

`site_deploy_client_id` is the client ID bash-365.com already has as `AZURE_CLIENT_ID`: adoption kept the same app. If they differ, stop and find out why before going on.

## 5. Production, adopting the Static Web App

```bash
cd ../prod
tofu init
tofu plan -out=tfplan
```

Expect `module.web.azurerm_static_web_app.this` imported, with at most an in-place update that adds the four tags. Nothing else, and no change to `app_settings`, which the module ignores.

```bash
tofu apply tfplan && rm tfplan
```

Then run Plan from the Actions tab: it should sign in as the plan identity and report no changes.

## 6. Clean up, in a pull request

- Delete `azure/foundation/imports.tf`, `azure/prod/imports.tf` (its `adopt` variable is in it), and the `adopt` variable in `azure/foundation/variables.tf`. Delete both `adopt.auto.tfvars.json` files.
- In bash-365/bash-365.com, retire `infra/azure/bootstrap.sh`, `main.bicep` and `parameters.prod.json`, and point its docs at this repository. Keep `cutover.sh` until the custom domains are adopted (README, "Not yet managed").
- Once bash-365.com#114 is on main, remove the site's `bash-365-pull-request` credential: no workflow signs in with it anymore.
- When the policy's compliance report is clean (Azure portal → Policy → Compliance), set `enforce_allowed_locations = true`.
