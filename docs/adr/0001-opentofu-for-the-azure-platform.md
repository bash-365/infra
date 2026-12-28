# ADR 0001 — OpenTofu builds and manages the organization's Azure platform, from one repository

- **Status**: proposed
- **Date**: 2026-12-15
- **Deciders**: proposed by Claude Code at the maintainer's request; accepted when the maintainer merges the pull request
- **Related**: bamr87/bamr87 constitution § 32 (Terraform, OpenTofu-compatible), [ADR 0003](https://github.com/bamr87/bamr87/blob/main/docs/adr/0003-fleet-platform-nodes-iac-and-scale-out.md) and [ADR 0018](https://github.com/bamr87/bamr87/blob/main/docs/adr/0018-clouds-as-fleet-targets.md); bash-365/bash-365.com `infra/azure/` and its ADR 0004; BASH's [cloud charter](https://www.bash-365.com/tools/business/cloud-charter/)

## Context

The maintainer asked for a repository named `infra` that uses OpenTofu to build and manage the organization's IaaS platform, which is Azure today.

What exists was made by hand. bash-365.com's `infra/azure/bootstrap.sh`, run once from a workstation, created the resource group `rg-bash365-prod`, the Entra app `sp-bash365-swa-github` with its service principal, federated credentials and Contributor role, and deployed `main.bicep`'s Static Web App `swa-bash365-prod`. Nothing records the result, and nothing notices when it changes. bash-365.com's own docs warn against running the script again: its Bicep replaces production's app settings. The credential `develop` needs for ADR 0004's staging environment is still a command for the maintainer to run.

The fleet's standard has moved since ADR 0018 kept Azure on Bicep. Constitution § 32 makes OpenTofu-compatible HCL the standard for infrastructure. It allows existing Azure Bicep to stay until a fan-out migrates it, and it sets the platform rules: remote state with locking; OIDC, never long-lived keys; no secrets in code or outputs; CI plans and never applies; four tags on every resource; a budget alert for each billed provider; fmt, validate, tflint and checkov in CI.

Three facts shaped the design, all checked against the provider source (azurerm v5.16.0):

1. Reading a Static Web App calls `listSecrets` and `listAppSettings`. Its state therefore holds the deployment token and every app setting, including the site's Claude OAuth token. A plan identity with Reader alone cannot refresh it.
2. `app_settings` is not marked sensitive; only `api_key` is. A plan that shows the whole resource (an import, a create, a replacement) prints the app settings in clear.
3. The repository is public, as all of the organization's are, and on the Free plan an environment's required reviewers work only on a public repository. A public repository's Actions logs, run summaries and artifacts are readable by anyone.

## Decision

1. **One repository for the platform.** bash-365/infra declares the subscription's shared layer and its workloads, so the platform is in one place and has one set of identities and one state account. bash-365.com keeps its deploy workflow and stops keeping infrastructure: its `infra/azure/` is retired once this repository has adopted what it made. That is the § 32 fan-out for bash-365.com, done here rather than in its own `infra/`. A workload repository may still keep its own `infra/` later, behind the same modules.
2. **Two kinds of root, split by privilege.** `azure/foundation` holds what grants power: identities, role assignments, resource groups, the state account, the budget and the policy. The maintainer plans and applies it from a workstation, as the hub does `infra/gcp/foundation`, and no CI identity can change it or reach its state. An environment root (`azure/prod` today) holds the resources inside a workload's resource group. CI plans it as `sp-bash365-infra-plan`: Reader, a two-action custom role for fact 1, and read access to the workloads' state, planning without a lock. The Apply workflow applies it as `sp-bash365-infra-apply` (Contributor on the workload groups), whose only federated credential is the `production` environment. The maintainer starts Apply and approves that environment, and the run applies only a plan whose list of changes matches the one approved.
3. **State in Azure Storage, through Entra ID only.** One account (Standard GRS, shared keys off, versioning, 30-day soft delete for blobs and containers, a delete lock) with two containers: the foundation's, which only operators reach, and the workloads', which CI reaches too. OpenTofu's state encryption is not used for now. Every principal that can read the state (the operators and the two CI identities) can already read the same secrets from Azure directly, so encryption would add a passphrase to keep, and to lose, without narrowing who can read them. It would also make the state unreadable to Terraform, against § 32.1's "should stay interchangeable". Revisit if a principal is given state access without access to the resources, or if state starts holding a secret its readers cannot otherwise reach.
4. **No plan is ever printed where the public can read it (fact 2 and fact 3).** CI writes a plan to a file, never to the log, and prints `scripts/plan-summary.sh`'s list: addresses, actions and attribute names, never values. No plan is uploaded as an artifact; Apply plans again in its own job. The first applies, whose import plans show every attribute, run from a workstation.
5. **Adopt, do not recreate.** Existing objects are imported with `import` blocks, whose IDs `scripts/adopt-ids.sh` looks up. The site's app settings stay its deploy workflow's (`ignore_changes`). Credential names stay as `bootstrap.sh` wrote them, because a renamed credential is a replaced one. `develop`'s staging credential is declared here, so ADR 0004's manual step becomes a reviewed change.
6. **The charter, as code.** Every resource carries `project`, `env`, `managed-by` and `source`. The subscription gets a monthly budget alert at 50 and 90 percent of actual spend and at a 100 percent forecast. The built-in Allowed locations policy (westus2) is assigned in report-only mode until its compliance report is clean.
7. **Versions constrained and locked.** OpenTofu is pinned exactly for CI (`.opentofu-version`). Providers use `~>`, and each root commits its lock file with hashes for four platforms. Dependabot proposes provider and Action updates, and Actions are pinned by commit SHA. This departs from the hub's node infrastructure ("floors only, no lock file") on purpose: a saved plan must be applied with the providers it was made with, and § 32.3 allows version constraints as a documented exception.
8. **One interface per capability.** `modules/<capability>/<provider>`, with `static-site` and `github-oidc` implemented for Azure. Google Cloud and AWS implementations are written when a workload needs them; § 32.5 mandates no spend.

## Consequences

**Positive**

- Azure is declared, reviewed and checked weekly for drift. A change is a pull request with a plan, and an apply needs the maintainer's approval in GitHub.
- No credential is stored anywhere. Each CI identity reaches one resource group's worth of the platform, and none can grant itself more.
- bash-365.com's open steps for ADR 0004 (the `develop` credential) and its don't-rerun warning go away with its `infra/azure/`.

**Negative**

- A pull request's plan shows which resources and attributes change, not their new values. Reviewing values means planning locally.
- The foundation relies on the maintainer's workstation and is not planned in CI. A change to it is only as reviewed as the local plan read before applying.
- Adoption is a one-time manual procedure ([first-apply.md](../runbooks/first-apply.md)), and the import blocks and `adopt` variables must be removed after it.
- Two federated credentials and one storage account to keep, where before there were none.

## Alternatives considered

- **Keep Azure in Bicep** (ADR 0018). Rejected: § 32 supersedes it for new work and allows the migration, and the maintainer asked for OpenTofu.
- **Terraform.** Rejected: under the Business Source License since 1.6; the fleet's tool is OpenTofu (ADR 0003).
- **Apply on merge.** Rejected: § 32.3 says CI must not apply.
- **One CI identity for plan and apply.** Rejected: a pull request would then sign in with write access. With two, a pull request can read the platform but not change it.
- **CI applies the foundation too.** Rejected: CI would need Owner on the subscription and the right to write Entra applications, enough to grant itself anything.
- **A private repository.** Rejected for now: the Free plan offers required reviewers only on public repositories, and the approval gate is decision 2. Decision 4 is what makes a public repository safe.
- **Encrypt state and plans** with OpenTofu's `pbkdf2` and `aes_gcm`. Deferred (decision 3); it is the first thing to reach for if decision 3's conditions change.
