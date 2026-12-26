#!/usr/bin/env bash
set -euo pipefail

APP="${1:?Usage: add_focus.sh <Sakina.app> <profile> <signing identity>}"
PROFILE="${2:?Provisioning profile required}"
SIGNING_IDENTITY="${3:?Signing identity required}"
SCRIPTS="$(cd "$(dirname "$0")" && pwd)"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

codesign -d --entitlements - --xml "$APP" > "$WORK/signed.plist"
python3 "$SCRIPTS/provisioning.py" entitlements "$WORK/signed.plist" "$PROFILE" > "$WORK/Sakina.entitlements"
cp "$PROFILE" "$APP/Contents/embedded.provisionprofile"
codesign --force --sign "$SIGNING_IDENTITY" --options runtime --timestamp \
  --entitlements "$WORK/Sakina.entitlements" "$APP"
