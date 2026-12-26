#!/usr/bin/env bash
# Selects the newest Xcode 26 of a GitHub macOS image for the next steps of the job (#954): writes DEVELOPER_DIR to $GITHUB_ENV.
# Releases only (Xcode_26.6.app), never a beta or another major version; fails when there is none. The choice is a notice on the run,
# and a warning when it is not the version the checks were last read with. Works with bash 3.2.
set -euo pipefail

EXPECTED=26.6
apps="${APPLICATIONS_DIR:-/Applications}"
newest=$(find "$apps" -maxdepth 1 -name 'Xcode_26*.app' | grep -E '/Xcode_26(\.[0-9]+)*\.app$' | sort -V | tail -1 || true)
if [ -z "$newest" ]; then
  echo "::error title=Xcode 26::no Xcode_26.x.app in $apps"
  ls "$apps"
  exit 1
fi
version=$(basename "$newest" .app)
version=${version#Xcode_}
case "$version" in
  "$EXPECTED"|"$EXPECTED".*) echo "::notice title=Xcode::Xcode $version" ;;
  *) echo "::warning title=Xcode::the image's newest Xcode 26 is $version, not $EXPECTED: when the checks pass, change EXPECTED in scripts/select_xcode26.sh" ;;
esac
echo "DEVELOPER_DIR=$newest/Contents/Developer" >> "$GITHUB_ENV"
