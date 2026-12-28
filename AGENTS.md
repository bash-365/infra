# AGENTS.md: AI agent guide for bash-365/infra

> Cross-tool entry point for AI coding agents (Claude Code, GitHub Copilot, Codex, Cursor and others), following the [agents.md](https://agents.md/) convention. `CLAUDE.md` imports this file; it is the canonical agent file for this repository.

## What this repo is

OpenTofu for BASH Consulting's IaaS platform: one Azure subscription today. [README.md](README.md) is the map; [ADR 0001](docs/adr/0001-opentofu-for-the-azure-platform.md) is the why. The org's operating rules (bash-365/bash-365.com `brain/notes/org-operating-rules.md`) apply here: a short-lived `<type>/<slug>` branch, Conventional Commits, a draft pull request, merge commits only, and Amr merges. Where this file is more specific, it wins.

## Gates

Run these before you open a pull request, and write in it which ran and what they printed. A gate you could not run is reported as not run.

```bash
tofu fmt -check -recursive
for d in azure/foundation azure/prod modules/*/azure; do
  tofu -chdir="$d" init -backend=false -input=false && tofu -chdir="$d" validate || break
  [ -d "$d/tests" ] && { tofu -chdir="$d" test || break; }
done
tflint --init --config "$PWD/.tflint.hcl" && tflint --recursive --config "$PWD/.tflint.hcl"
checkov --directory . --config-file .checkov.yaml
```

The versions CI uses are in `.opentofu-version` and `.github/workflows/checks.yml`.

## Rules

1. **Never apply, never plan against Azure.** An agent's evidence is `validate` and the offline tests, whose providers are mocked. Applying is the maintainer's: through the Apply workflow for `azure/prod`, from a workstation for `azure/foundation`.
2. **Never print or paste a plan, a `tofu show` or state.** They can hold secrets the provider does not mark sensitive: `azurerm_static_web_app.app_settings` carries the site's chat credential. This repository and its Actions logs are public. CI prints only `scripts/plan-summary.sh`, which lists addresses, actions and attribute names; keep it that way, and never add a step that prints a plan, uploads one or posts one.
3. **Nothing that identifies the account is committed.** No subscription, tenant or object ID, and no email address: they come from `operator.auto.tfvars` (gitignored) or Actions secrets. GitHub OIDC subject prefixes and resource names are not secrets and are committed.
4. **The site's app settings are its deploy workflow's.** bash-365.com's `azure-swa.yml` sets them on every production deploy. Never declare `app_settings`, and never remove the module's `ignore_changes`.
5. **Every taggable resource carries the four tags**: `project`, `env`, `managed-by`, `source` (ADR 0018; constitution § 32.3).
6. **Put a resource in the right root.** Identities, role assignments, resource groups, state storage, budgets and policy belong in `azure/foundation`. A resource inside a workload's resource group belongs in an environment root (`azure/prod`). A workload's capability is a module under `modules/<capability>/<provider>` behind the interface in `modules/README.md`.
7. **Gated changes get the `needs-amr` label**: anything in `azure/foundation`, a new paid resource (with a cost note in the pull request), a removed `prevent_destroy`, and any change to the workflows' permissions or identities.
8. **Versions are constrained and locked.** Providers use `~>` and each root commits `.terraform.lock.hcl` with hashes for four platforms. After a provider change, run `tofu providers lock -platform=linux_amd64 -platform=linux_arm64 -platform=darwin_amd64 -platform=darwin_arm64` in the root. Actions are pinned by commit SHA, with the version in a comment.
9. **checkov findings are fixed, or skipped beside the resource with the reason** (`#checkov:skip=ID:reason`). Never skip one repo-wide.
10. **A change made in Azure outside OpenTofu is drift.** Monday's Plan run fails on it. Bring the code to match, or put Azure back; never ignore an attribute to make drift disappear unless something else owns it by design, as rule 4.

## Foot-guns

- An `import` block makes `tofu test` panic ("Importing is not supported in testing context"). So every import here is in a `for_each` over IDs that `scripts/adopt-ids.sh` writes, which is empty in tests.
- An Entra app's display name is not unique. Creating `sp-bash365-swa-github` again would leave bash-365.com signing in to the old one. That is why the foundation's `adopt` variable has no default.
- A federated credential's display name is part of its identity: renaming one replaces it.
- Reading a Static Web App calls `listSecrets` and `listAppSettings`, which Reader does not grant. The plan identity holds a custom role for exactly those two actions.
