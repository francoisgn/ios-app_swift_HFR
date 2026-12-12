#!/usr/bin/env bash
# Copy an app's data container from one installed bundle id to another on a connected iPhone (operator's Mac only).
# Use: moving a user's data from an Xcode-installed build under an old bundle id to the app under its new identity
# (2026-12-12: hfrplus.red.super.testfgu → com.francois-g.hfrbeta, docs/device-data-transfer.md), or any later change.
#
#   tooling/device-data/transfer-app-data.sh --device <udid> --from <old.bundle.id> --to <new.bundle.id> --work <dir>          # dry run
#   tooling/device-data/transfer-app-data.sh --device <udid> --from <old.bundle.id> --to <new.bundle.id> --work <dir> --apply  # writes
#
# Both apps must be installed on the device, the target one from Xcode (development-signed): iOS refuses writes to the
# container of a TestFlight or App Store install. The Keychain (session, credentials) is never copied: log in again.
# A TestFlight build of the same bundle id installed afterwards keeps the container, so the data follows it.
# Runs with the macOS bash 3.2.
set -euo pipefail

if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
  C_OK=$'\033[32m'; C_WARN=$'\033[33m'; C_KO=$'\033[31m'; C_DIM=$'\033[2m'; C_OFF=$'\033[0m'
else
  C_OK=""; C_WARN=""; C_KO=""; C_DIM=""; C_OFF=""
fi
ok()   { printf '%s[ok]%s %s\n' "$C_OK" "$C_OFF" "$*"; }
warn() { printf '%s[warn]%s %s\n' "$C_WARN" "$C_OFF" "$*"; }
ko()   { printf '%s[ko]%s %s\n' "$C_KO" "$C_OFF" "$*" >&2; }
info() { printf '%s[..]%s %s\n' "$C_DIM" "$C_OFF" "$*"; }
die()  { ko "$*"; exit 1; }

DEVICE="" FROM="" TO="" WORK="" APPLY=0
while [ $# -gt 0 ]; do
  case "$1" in
    --device) DEVICE="${2:?}"; shift 2 ;;
    --from)   FROM="${2:?}"; shift 2 ;;
    --to)     TO="${2:?}"; shift 2 ;;
    --work)   WORK="${2:?}"; shift 2 ;;
    --apply)  APPLY=1; shift ;;
    -h|--help) sed -n '2,13p' "$0"; exit 0 ;;
    *) die "Unknown option: $1 (see --help)." ;;
  esac
done
[ -n "$DEVICE" ] && [ -n "$FROM" ] && [ -n "$TO" ] && [ -n "$WORK" ] || die "Missing option: --device, --from, --to and --work are required."
[ "$FROM" != "$TO" ] || die "--from and --to are the same bundle id."
case "$WORK" in /*) ;; *) die "--work must be an absolute path (outside the repository: it holds personal data)." ;; esac
# Inside a repository? Asked of the nearest existing folder, so a folder still to create is caught too.
probe="$WORK"; while [ ! -d "$probe" ]; do probe=$(dirname "$probe"); done
if top=$(git -C "$probe" rev-parse --show-toplevel 2>/dev/null); then die "--work is inside the git repository $top: pick a folder outside it."; fi
command -v xcrun >/dev/null || die "xcrun not found: run on a Mac with Xcode."

info "Device $DEVICE: checking that both apps are installed"
apps=$(xcrun devicectl device info apps --device "$DEVICE" --include-all-apps 2>/dev/null) || die "Device $DEVICE not reachable (unlocked, trusted, on the same Wi-Fi or cable?)."
printf '%s\n' "$apps" | grep -qF " $FROM " || die "$FROM is not installed on the device."
printf '%s\n' "$apps" | grep -qF " $TO " || die "$TO is not installed: install it from Xcode (Run on the device) first."
ok "Both apps installed."

mkdir -p "$WORK"; chmod 700 "$WORK"
SRC="$WORK/from-$FROM"; DST="$WORK/to-$TO"; BEFORE="$WORK/before-$TO"
[ ! -e "$SRC" ] || die "$SRC already exists: use a new --work folder (nothing is overwritten)."

info "Copying the container of $FROM from the device"
mkdir -p "$SRC"
xcrun devicectl device copy from --device "$DEVICE" --domain-type appDataContainer --domain-identifier "$FROM" \
  --source / --destination "$SRC" >/dev/null || die "Copy from $FROM failed."
ok "Pulled $(find "$SRC" -type f | wc -l | tr -d ' ') files ($(du -sh "$SRC" | cut -f1))."

info "Preparing the data for $TO"
rm -rf "$DST"; mkdir -p "$DST"
( cd "$SRC" && tar -cf - . ) | ( cd "$DST" && tar -xf - )
# Left out: caches, the OS's launch snapshots and scene state, temporary files.
for x in "Library/Caches" "Library/SplashBoard" "Library/Saved Application State" "Library/LanguageModeling" "tmp"; do
  [ -e "$DST/$x" ] && rm -rf "${DST:?}/$x" && info "  left out: $x"
done
if [ -f "$DST/Library/Preferences/$FROM.plist" ]; then
  mv "$DST/Library/Preferences/$FROM.plist" "$DST/Library/Preferences/$TO.plist"
  ok "Preferences renamed: $FROM.plist → $TO.plist"
else
  warn "No Library/Preferences/$FROM.plist: no preferences to carry over."
fi
find "$DST" -type f | sed "s#^$DST/#  #" | sort > "$WORK/files-to-copy.txt"
ok "$(wc -l < "$WORK/files-to-copy.txt" | tr -d ' ') files ready ($(du -sh "$DST" | cut -f1)), list in $WORK/files-to-copy.txt"

if [ "$APPLY" -eq 0 ]; then
  warn "Dry run: nothing written to the device. Quit $TO on the device, then rerun with --apply (and a new --work folder)."
  exit 0
fi

info "Saving the current container of $TO before writing"
mkdir -p "$BEFORE"
xcrun devicectl device copy from --device "$DEVICE" --domain-type appDataContainer --domain-identifier "$TO" \
  --source / --destination "$BEFORE" >/dev/null || die "Could not save the current container of $TO: nothing written."
ok "Saved to $BEFORE"

info "Writing the data into $TO"
xcrun devicectl device copy to --device "$DEVICE" --domain-type appDataContainer --domain-identifier "$TO" \
  --source "$DST/." --destination / >/dev/null || die "Copy to $TO failed (installed from Xcode? quit on the device?). Previous state in $BEFORE."
ok "Done. Open $TO on the device and log in again (the Keychain is not copied). Keep $WORK until checked, then delete it (personal data)."
