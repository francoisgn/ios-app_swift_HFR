#!/usr/bin/env bash
# Repository configuration for SwiftHFR on francoisgn/ios-app_swift_HFR (ADR 0005; branch model A, docs/DELIVERY.md).
# Run from a machine with the GitHub CLI (gh auth login):
#   ./scripts/configure-repo.sh                   # labels (write access) + rulesets of dev-swift, beta, master (admin)
#   ./scripts/configure-repo.sh --repo-wide       # + repository-wide security and merge settings (admin)
# Without admin rights the script syncs the labels and skips the rest; the owner can import .github/rulesets/*.json
# from Settings → Rules → Rulesets instead. Idempotent: safe to re-run after changing required checks.
# While GitHub Actions are disabled on the repository, no check ever reports: the rulesets are then applied without
# their required_status_checks rule (a warning says so), and a re-run once Actions are on applies them in full.
set -euo pipefail

REPO="${CONFIGURE_REPO:-francoisgn/ios-app_swift_HFR}"
RULESETS="$(dirname "$0")/../.github/rulesets"
REPO_WIDE=false
for arg in "$@"; do
  case "$arg" in
    --repo-wide) REPO_WIDE=true ;;
    *) echo "Unknown option: $arg" >&2; exit 1 ;;
  esac
done

command -v yq >/dev/null || { echo "yq is required for the label sync (brew install yq)" >&2; exit 1; }

# Creates the ruleset from its JSON file, or updates the existing one with the same name.
# Without GitHub Actions the required checks never report and would block every PR: that rule is left out then.
apply_ruleset() {
  local file="$1" name id body
  name=$(jq -r .name "$file")
  body=$(jq -c . "$file")
  if [[ "$ACTIONS_ON" != "true" ]] && jq -e '.rules[] | select(.type == "required_status_checks")' "$file" >/dev/null; then
    body=$(jq -c '.rules |= map(select(.type != "required_status_checks"))' "$file")
    echo "  warning: GitHub Actions are disabled on $REPO: '$name' applied without its required checks." >&2
  fi
  id=$(gh api "repos/$REPO/rulesets" --jq ".[] | select(.name == \"$name\") | .id")
  if [[ -n "$id" ]]; then
    gh api -X PUT "repos/$REPO/rulesets/$id" --input - >/dev/null <<<"$body"
  else
    gh api -X POST "repos/$REPO/rulesets" --input - >/dev/null <<<"$body"
  fi
  echo "  ruleset '$name' applied"
}

echo "› Labels (the 'Sync labels' workflow cannot be dispatched from a non-default branch)"
yq -o=json '.' "$(dirname "$0")/../.github/labels.yml" | jq -c '.[]' | while read -r label; do
  gh label create "$(jq -r .name <<<"$label")" --repo "$REPO" \
    --color "$(jq -r .color <<<"$label")" \
    --description "$(jq -r .description <<<"$label")" \
    --force
done

if [[ "$(gh api "repos/$REPO" --jq .permissions.admin)" != "true" ]]; then
  echo "› $(gh api user --jq .login) is not admin on $REPO: rulesets and security settings skipped."
  echo "  The owner imports .github/rulesets/*.json from"
  echo "  Settings → Rules → Rulesets → New ruleset → Import a ruleset, or runs this script."
  exit 0
fi

ACTIONS_ON=$(gh api "repos/$REPO/actions/permissions" --jq .enabled)

echo "› Rulesets (branch model A: dev-swift → beta → master)"
# dev-swift: PR, squash only, the CI checks. Check names must match the job names in .github/workflows (update the
# JSON if a job is renamed). beta and master: PR with a merge commit (a promotion keeps the histories identical),
# the branch-flow guard (branch-flow.yml) as their only check.
apply_ruleset "$RULESETS/dev-swift.json"
apply_ruleset "$RULESETS/beta.json"
apply_ruleset "$RULESETS/master.json"

if $REPO_WIDE; then
  echo "› Security: Dependabot alerts, private vulnerability reporting, secret scanning + push protection"
  gh api -X PUT "repos/$REPO/vulnerability-alerts" >/dev/null
  gh api -X PUT "repos/$REPO/private-vulnerability-reporting" >/dev/null
  gh api -X PATCH "repos/$REPO" --input - >/dev/null <<'JSON'
{"security_and_analysis":{"secret_scanning":{"status":"enabled"},"secret_scanning_push_protection":{"status":"enabled"}}}
JSON

  echo "› Merge settings: auto-merge allowed (each ruleset picks its merge method); head branches deleted after merge"
  # delete_branch_on_merge: operator, 2026-11-11 (#773 item 3): 99 merged branches had piled up; cloud sessions cannot delete them.
  gh api -X PATCH "repos/$REPO" -F allow_auto_merge=true -F delete_branch_on_merge=true >/dev/null

  echo "› Workflow token: read-only by default, Actions cannot approve PRs"
  gh api -X PUT "repos/$REPO/actions/permissions/workflow" \
    -f default_workflow_permissions=read -F can_approve_pull_request_reviews=false >/dev/null
fi

echo "✓ Done."
