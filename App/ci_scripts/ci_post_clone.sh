#!/usr/bin/env bash
# Xcode Cloud post-clone step (docs/DELIVERY.md): writes the git-ignored App/Config/Secrets.xcconfig from the secret
# environment variables of the Xcode Cloud workflow, because a Beta or Release build without its keys fails (#1581,
# scripts/check-secrets.sh) and a fresh clone has no such file (ADR 0007).
# Xcode Cloud runs the ci_scripts folder that sits next to the project (App/SwiftHFR.xcodeproj), hence its place.
# The variable names are the keys of App/Config/Secrets.xcconfig.example: a `KEY =` line is required, a commented
# `// KEY =` line is optional (written only when the variable is set). Values are never printed, only names.
# Outside Xcode Cloud (CI_XCODE_CLOUD unset) it does nothing, so it never overwrites a developer's own file.
set -euo pipefail

if [[ "${CI_XCODE_CLOUD:-}" != "TRUE" ]]; then
  echo "ci_post_clone: not on Xcode Cloud (CI_XCODE_CLOUD is not TRUE), nothing to do."
  exit 0
fi

# Xcode Cloud sets CI_PRIMARY_REPOSITORY_PATH to the clone; fall back on this script's location.
root="${CI_PRIMARY_REPOSITORY_PATH:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
example="$root/App/Config/Secrets.xcconfig.example"
target="$root/App/Config/Secrets.xcconfig"
[[ -f "$example" ]] || { echo "error: ci_post_clone: $example not found." >&2; exit 1; }

required=()
optional=()
while IFS= read -r line; do
  if [[ "$line" =~ ^([A-Z][A-Z0-9_]*)[[:space:]]*= ]]; then
    required+=("${BASH_REMATCH[1]}")
  elif [[ "$line" =~ ^//[[:space:]]*([A-Z][A-Z0-9_]*)[[:space:]]*= ]]; then
    optional+=("${BASH_REMATCH[1]}")
  fi
done < "$example"
[[ ${#required[@]} -gt 0 ]] || { echo "error: ci_post_clone: no key found in $example." >&2; exit 1; }

missing=()
for name in "${required[@]}"; do
  [[ -n "${!name:-}" ]] || missing+=("$name")
done
if [[ ${#missing[@]} -gt 0 ]]; then
  echo "error: ci_post_clone: missing Xcode Cloud environment variable(s): ${missing[*]}." >&2
  echo "Add them as secrets to the workflow (App Store Connect > Xcode Cloud > Manage Workflows > Environment), see docs/DELIVERY.md." >&2
  exit 1
fi

# One `NAME = value` line per variable. In an xcconfig `//` starts a comment: a URL is written https:/$()/host.
# A line break would end the value early and start another setting: refused.
# shellcheck disable=SC2016 # a literal $(): the xcconfig spelling of an empty value between the two slashes
xcconfig_slashes='/$()/'
write_setting() {
  local name="$1" value="${!1}"
  if [[ "$value" == *$'\n'* || "$value" == *$'\r'* ]]; then
    echo "error: ci_post_clone: $name holds a line break." >&2
    return 1
  fi
  printf '%s = %s\n' "$name" "${value//\/\//$xcconfig_slashes}"
}

umask 077
trap 'rm -f "$target.tmp"' EXIT
set_optional=()
{
  echo "// Written by App/ci_scripts/ci_post_clone.sh from the Xcode Cloud environment. Never committed (ADR 0007)."
  for name in "${required[@]}"; do write_setting "$name"; done
  for name in ${optional[@]+"${optional[@]}"}; do
    if [[ -n "${!name:-}" ]]; then write_setting "$name"; set_optional+=("$name"); fi
  done
} > "$target.tmp"
mv "$target.tmp" "$target"
written="${required[*]}"
if [[ ${#set_optional[@]} -gt 0 ]]; then written="$written ${set_optional[*]}"; fi
echo "ci_post_clone: wrote App/Config/Secrets.xcconfig: $written."
