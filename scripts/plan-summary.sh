#!/usr/bin/env bash
# Print what a saved plan would do as a Markdown table: each resource's address,
# its actions, and for an update the names of the attributes it changes.
#
# Never a value. This repository is public, and so are its Actions logs and run
# summaries; a provider does not mark every secret sensitive (azurerm's
# static_web_app app_settings, for one), so a plan's own text can hold one.
# The Plan and Apply workflows print this instead (AGENTS.md).
#
# Usage: scripts/plan-summary.sh <root directory> <saved plan file in it>
# Needs: tofu, jq.

set -euo pipefail

if [[ $# -ne 2 ]]; then
  echo "usage: $0 <root directory> <saved plan file>" >&2
  exit 2
fi

tofu -chdir="$1" show -json "$2" | jq -r '
  def changed_attributes:
    (.change.before // {}) as $b
    | (.change.after // {}) as $a
    | [($a | keys[]), ($b | keys[])] | unique
    | map(select($b[.] != $a[.]))
    | join(", ");

  [ .resource_changes[]?
    | select(.change.actions != ["no-op"] or .change.importing != null)
    | "| `\(.address)` | \(if .change.actions == ["no-op"] then "import" else (.change.actions | join(" + ")) + (if .change.importing != null then " (import)" else "" end) end) | \(if .change.actions == ["update"] then changed_attributes else "" end) |"
  ] as $rows
  | if ($rows | length) == 0 then "No changes."
    else (["| Resource | Action | Attributes changed |", "| --- | --- | --- |"] + $rows | join("\n"))
    end
'
