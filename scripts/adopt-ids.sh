#!/usr/bin/env bash
# Look up the Azure and Entra objects that exist already, and write their IDs
# where the roots' import blocks read them:
#
#   azure/foundation/adopt.auto.tfvars.json   the site's resource group, its
#                                             Entra app, service principal,
#                                             federated credentials and role
#   azure/prod/adopt.auto.tfvars.json         the site's Static Web App
#
# Both files are gitignored. Reads only; changes nothing in Azure or Entra.
# Today the objects are what bash-365/bash-365.com's infra/azure/bootstrap.sh
# and main.bicep made by hand. An object not found is left out, and the plan
# creates it. Run it again any time: it rewrites both files.
#
# Usage: az login, then scripts/adopt-ids.sh
# Needs: az, python3.

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="sp-bash365-swa-github"
RG_NAME="rg-bash365-prod"
SWA_NAME="swa-bash365-prod"

command -v az >/dev/null || { echo "az CLI is required." >&2; exit 1; }
az account show >/dev/null 2>&1 || { echo "Not signed in. Run: az login" >&2; exit 1; }

echo "Subscription: $(az account show --query name -o tsv)"

rg_id="$(az group show --name "$RG_NAME" --query id -o tsv 2>/dev/null || true)"
swa_id=""
if [[ -n "$rg_id" ]]; then
  swa_id="$(az staticwebapp show --name "$SWA_NAME" --resource-group "$RG_NAME" --query id -o tsv 2>/dev/null || true)"
fi

app_count="$(az ad app list --display-name "$APP_NAME" --query 'length(@)' -o tsv)"
if [[ "$app_count" -gt 1 ]]; then
  echo "$app_count Entra apps are named $APP_NAME. Decide which one bash-365.com signs in as, and adopt it by hand." >&2
  exit 1
fi

app_oid="" sp_oid="" role_id="" creds="[]"
if [[ "$app_count" -eq 1 ]]; then
  app_oid="$(az ad app list --display-name "$APP_NAME" --query '[0].id' -o tsv)"
  app_cid="$(az ad app list --display-name "$APP_NAME" --query '[0].appId' -o tsv)"
  sp_oid="$(az ad sp list --filter "appId eq '$app_cid'" --query '[0].id' -o tsv)"
  creds="$(az ad app federated-credential list --id "$app_oid" --query '[].{name:name, id:id, subject:subject}' -o json)"
  if [[ -n "$rg_id" && -n "$sp_oid" ]]; then
    role_id="$(az role assignment list --assignee "$sp_oid" --scope "$rg_id" --role Contributor \
      --query "[?scope=='$rg_id'].id | [0]" -o tsv)"
  fi
fi

python3 -I - "$ROOT" "$rg_id" "$app_oid" "$sp_oid" "$role_id" "$creds" "$swa_id" <<'PY'
import json
import sys

root, rg, app, sp, role, creds, swa = sys.argv[1:]
declared = {"bash-365-main", "bash-365-pull-request", "bash-365-develop"}

foundation = {}
if rg:
    foundation["site_resource_group_id"] = rg
if app:
    foundation["site_application_object_id"] = app
if sp:
    foundation["site_service_principal_object_id"] = sp
if role:
    foundation["site_role_assignment_id"] = role
found = json.loads(creds or "[]")
if found:
    foundation["site_credential_ids"] = {c["name"]: c["id"] for c in found}

prod = {"site_static_web_app_id": swa} if swa else {}

for path, adopt in (
    (f"{root}/azure/foundation/adopt.auto.tfvars.json", foundation),
    (f"{root}/azure/prod/adopt.auto.tfvars.json", prod),
):
    with open(path, "w") as f:
        json.dump({"adopt": adopt}, f, indent=2)
        f.write("\n")

def say(label, value):
    print(f"  {label:<34} {'found' if value else 'not found: will be created'}")

print("azure/foundation adopts:")
say("resource group rg-bash365-prod", rg)
say("Entra app sp-bash365-swa-github", app)
say("its service principal", sp)
say("its Contributor role on the group", role)
for c in found:
    state = "adopted" if c["name"] in declared else "NOT declared: left as it is, unmanaged"
    print(f"  credential {c['name']:<23} {state} ({c['subject']})")
for name in sorted(declared - {c["name"] for c in found}):
    print(f"  credential {name:<23} not found: will be created")
print("azure/prod adopts:")
say("Static Web App swa-bash365-prod", swa)
PY
