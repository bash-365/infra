# infra

OpenTofu for BASH Consulting's IaaS platform. Today the platform is one Azure subscription, and this repository declares all of it that is managed: where OpenTofu keeps its state, the identities GitHub Actions signs in as and the roles they hold, the governance every resource inherits (four tags, a budget alert, an allowed-locations policy), and the workloads, which today are bash-365.com's Static Web App.

Why it is built this way is [ADR 0001](docs/adr/0001-opentofu-for-the-azure-platform.md). It applies the fleet's infrastructure standard, constitution § 32 of [bamr87/bamr87](https://github.com/bamr87/bamr87/blob/main/docs/constitution.md).

## Layout

| Path | What it declares | Who applies it |
| --- | --- | --- |
| [`azure/foundation/`](azure/foundation) | The state storage, every resource group, the GitHub OIDC identities and their roles, the budget alert and the location policy | The maintainer, from a workstation |
| [`azure/prod/`](azure/prod) | Production's workloads: bash-365.com's Static Web App | The Apply workflow, once the maintainer approves |
| [`modules/`](modules/README.md) | One interface per capability, one implementation per provider: `static-site/azure`, `github-oidc/azure` | Used by the roots |
| [`scripts/`](scripts) | `adopt-ids.sh` for the first apply; `plan-summary.sh`, which CI prints in place of a plan | |
| [`docs/runbooks/first-apply.md`](docs/runbooks/first-apply.md) | Building the foundation and adopting what already exists | |

Each root keeps one state in the storage account `stbash365tfstate`: the foundation's in `tfstate-foundation`, which only operators can reach, and the environments' in `tfstate-workloads`, which CI can reach too.

## How a change reaches Azure

1. **Open a pull request.** Checks runs `tofu fmt`, `validate`, the offline tests (the providers are mocked), tflint and checkov. Plan plans `azure/prod` as the read-only plan identity and lists what would change in the run summary: addresses, actions and attribute names, never values.
2. **Merge it.** Plan runs again on `main` and says whether there is anything to apply.
3. **Run Apply** (Actions → Apply → Run workflow). It plans and lists the changes, then waits for you to approve the `production` environment. Only then can it sign in as the apply identity. It plans again and applies only if that plan lists exactly what you approved.

`azure/foundation` holds the identities and the roles, so no CI identity can change it: plan and apply it locally (below). Every Monday, Plan also checks `azure/prod` for drift and fails if Azure no longer matches `main`.

## Work locally

You need OpenTofu at the version in [`.opentofu-version`](.opentofu-version), the Azure CLI signed in (`az login`), and your object ID in the foundation's `operator_object_ids`, which grants you the state containers. Owner alone does not grant blob access through Entra ID.

```bash
export TF_VAR_subscription_id="$(az account show --query id -o tsv)"
tofu -chdir=azure/prod init
tofu -chdir=azure/prod plan
```

`azure/foundation` also reads `operator.auto.tfvars` (copy [the example](azure/foundation/operator.auto.tfvars.example)): your object ID, the budget's amount and who it alerts. It is gitignored, because the repository is public.

A local plan shows values, among them the site's app settings, which hold its chat credential. Never paste one into an issue, a pull request, a commit or a chat.

## Not yet managed

Known and not declared here yet, each to adopt in its own pull request:

- **bash-365.com's custom domains.** Its `infra/azure/cutover.sh` attaches `www.bash-365.com` and the apex, while [bash-365-apex](https://github.com/bash-365/bash-365-apex) serves an apex redirect from GitHub Pages. Which are attached to the Static Web App today is TBD (`az staticwebapp hostname list`).
- **The hub's bash-365 portal**, `swa-bash365-portal-prod` in `rg-bash365-portal-prod`, in Bicep in bamr87/bamr87 `infra/azure/portal`. Whether it is deployed, and whether it moves here, is TBD.
- **bashcrawl's Azure deployment.** Which subscription it is in is TBD.
- **Other providers.** `modules/` has Azure implementations only; Google Cloud and AWS are TBD (constitution § 32.2 and § 32.5: portability, no mandate to spend).

## Cost

The foundation adds one billed resource: the state storage account, which holds kilobytes at Standard GRS rates and sees a few thousand blob operations a month, so it costs a few cents. The first invoice will give the exact figure. Identities, role assignments, the budget and the policy cost nothing, and the Static Web App is on the Free plan.
