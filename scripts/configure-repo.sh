#!/usr/bin/env bash
# Repository configuration for SwiftHFR on francoisgn/ios-app_swift_HFR (ADR 0005; branch model A, docs/DELIVERY.md).
# Run from a machine with the GitHub CLI (gh auth login):
#   ./scripts/configure-repo.sh                   # labels (write access) + rulesets of dev-swift, beta, master, tags (admin)
#   ./scripts/configure-repo.sh --repo-wide       # + repository-wide security, merge and Actions settings (admin)
#   ./scripts/configure-repo.sh --no-labels ...   # skips the label sync (the 'Sync labels' workflow does it on dev-swift)
# Without admin rights the script syncs the labels and skips the rest; the owner can import .github/rulesets/*.json
# from Settings → Rules → Rulesets instead. Idempotent: safe to re-run after changing required checks.
# While GitHub Actions are disabled on the repository, no check ever reports: the rulesets are then applied without
# their required_status_checks rule (a warning says so), and a re-run once Actions are on applies them in full.
set -euo pipefail

REPO="${CONFIGURE_REPO:-francoisgn/ios-app_swift_HFR}"
RULESETS="$(dirname "$0")/../.github/rulesets"
REPO_WIDE=false
LABELS=true
for arg in "$@"; do
  case "$arg" in
    --repo-wide) REPO_WIDE=true ;;
    --no-labels) LABELS=false ;;
    *) echo "Unknown option: $arg" >&2; exit 1 ;;
  esac
done

if $LABELS; then
  command -v yq >/dev/null || { echo "yq is required for the label sync (brew install yq)" >&2; exit 1; }
fi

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

if $LABELS; then
  echo "› Labels (create or update only; the 'Sync labels' workflow does the same on a push to dev-swift)"
  yq -o=json '.' "$(dirname "$0")/../.github/labels.yml" | jq -c '.[]' | while read -r label; do
    gh label create "$(jq -r .name <<<"$label")" --repo "$REPO" \
      --color "$(jq -r .color <<<"$label")" \
      --description "$(jq -r .description <<<"$label")" \
      --force
  done
fi

if [[ "$(gh api "repos/$REPO" --jq .permissions.admin)" != "true" ]]; then
  echo "› $(gh api user --jq .login) is not admin on $REPO: rulesets and security settings skipped."
  echo "  The owner imports .github/rulesets/*.json from"
  echo "  Settings → Rules → Rulesets → New ruleset → Import a ruleset, or runs this script."
  exit 0
fi

if $REPO_WIDE; then
  # First, so that the rulesets below are applied with their required checks on a repository where Actions were off.
  echo "› Actions: on; every action must be pinned to a full commit SHA"
  gh api -X PUT "repos/$REPO/actions/permissions" -F enabled=true -f allowed_actions=all -F sha_pinning_required=true >/dev/null
fi
ACTIONS_ON=$(gh api "repos/$REPO/actions/permissions" --jq .enabled)

echo "› Rulesets (branch model A: dev-swift → beta → master; release tags)"
# dev-swift: PR, squash only, the ready-PR checks of ci.yml and codeql.yml. Check names must match the job names in
# .github/workflows (update the JSON if a job is renamed), pinned to the GitHub Actions app (integration_id 15368) so a
# commit status of the same name set by anything else never satisfies them. beta and master: PR with a merge commit (a
# promotion keeps the histories identical), the branch-flow guard (branch-flow.yml) plus « CI verdict » and « CodeQL
# verdict »: a promotion passes them without running anything (scripts/ci_scope.py); a hotfix/* PR must pass the full run.
# Admins bypass only through a PR (never a direct push). Tags v*: never moved nor deleted, no bypass.
apply_ruleset "$RULESETS/dev-swift.json"
apply_ruleset "$RULESETS/beta.json"
apply_ruleset "$RULESETS/master.json"
apply_ruleset "$RULESETS/tags.json"

if $REPO_WIDE; then
  echo "› Security: Dependabot alerts + security updates, private vulnerability reporting, secret scanning + push protection"
  gh api -X PUT "repos/$REPO/vulnerability-alerts" >/dev/null
  gh api -X PUT "repos/$REPO/automated-security-fixes" >/dev/null
  gh api -X PUT "repos/$REPO/private-vulnerability-reporting" >/dev/null
  gh api -X PATCH "repos/$REPO" --input - >/dev/null <<'JSON'
{"security_and_analysis":{"secret_scanning":{"status":"enabled"},"secret_scanning_push_protection":{"status":"enabled"}}}
JSON
  # Generic secrets (passwords, private keys) and validity checks need GitHub Secret Protection on some plans: try, warn.
  for feature in secret_scanning_non_provider_patterns secret_scanning_validity_checks; do
    gh api -X PATCH "repos/$REPO" --input - >/dev/null 2>&1 <<JSON || echo "  warning: $feature not available on this plan." >&2
{"security_and_analysis":{"$feature":{"status":"enabled"}}}
JSON
  done
  echo "› Code scanning: advanced setup only (codeql.yml); the default setup stays off, so nothing is analyzed twice"
  gh api -X PATCH "repos/$REPO/code-scanning/default-setup" -f state=not-configured >/dev/null
  echo "› Releases: immutable once published (assets and tag)"
  gh api -X PUT "repos/$REPO/immutable-releases" >/dev/null

  echo "› Merge settings: squash (dev-swift) and merge commit (beta, master), no rebase; auto-merge allowed; head branches"
  echo "  deleted after merge; PR authors always offered to update their branch; no wiki (unused); Discussions on (owner, 2026-12-11)"
  # delete_branch_on_merge: operator, 2026-11-11 (#773 item 3): 99 merged branches had piled up; cloud sessions cannot delete them.
  gh api -X PATCH "repos/$REPO" -F allow_squash_merge=true -F allow_merge_commit=true -F allow_rebase_merge=false \
    -F allow_auto_merge=true -F delete_branch_on_merge=true -F allow_update_branch=true -F has_wiki=false -F has_discussions=true >/dev/null

  echo "› Workflow token: read-only by default, Actions cannot approve PRs"
  gh api -X PUT "repos/$REPO/actions/permissions/workflow" \
    -f default_workflow_permissions=read -F can_approve_pull_request_reviews=false >/dev/null
  echo "› Actions event policies (.github/actions-policies/*.json)"
  # Since 2026-12-02 GitHub blocks pull_request_target in public repositories unless an event policy allows it: without
  # one, « Issue and claim » (pr-issue.yml) ends in startup_failure (#1010). The policy targets that workflow and
  # coderabbit-trigger.yml only, and only that event; neither checks out or runs the PR's code.
  for file in "$(dirname "$0")"/../.github/actions-policies/*.json; do
    name=$(jq -r .name "$file")
    id=$(gh api -H "X-GitHub-Api-Version: 2026-03-10" "repos/$REPO/actions/policies" \
      | jq -r --arg name "$name" '.policies[] | select(.name == $name) | .id')
    if [[ -n "$id" ]]; then
      gh api -X PUT -H "X-GitHub-Api-Version: 2026-03-10" "repos/$REPO/actions/policies/$id" --input "$file" >/dev/null
    else
      gh api -X POST -H "X-GitHub-Api-Version: 2026-03-10" "repos/$REPO/actions/policies" --input "$file" >/dev/null
    fi
    echo "  policy '$name' applied"
  done
  echo "› Actions: a first-time contributor's PR waits for approval before its workflows run"
  gh api -X PUT "repos/$REPO/actions/permissions/fork-pr-contributor-approval" \
    -f approval_policy=first_time_contributors >/dev/null
fi

echo "✓ Done."
