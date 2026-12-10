#!/usr/bin/env bash
# Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
# SPDX-License-Identifier: GPL-2.0-or-later
# Re-sign a local build with an Apple Development identity instead of ad hoc, for testing on our own Macs.
# Why: an ad hoc signature changes with every build, so macOS asks for keychain access to every account again.
# With a stable identity the designated requirement (bundle id + certificate) stays the same across builds, so
# "Always Allow" once per account is enough.
#
#   scripts/make-app.sh debug && scripts/sign-dev.sh            # dist/MacroSIP.app
#   scripts/sign-dev.sh path/to/MacroSIP.app
#   SIGN_DEV_IDENTITY=<SHA-1 or name> scripts/sign-dev.sh       # pick an identity explicitly
#
# Not for distribution (that needs a Developer ID Application certificate and notarization). Contains no secrets:
# the identity is looked up in the login keychain at run time.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="${1:-$ROOT/dist/MacroSIP.app}"
[ -d "$APP" ] || { echo "no app at $APP (run scripts/make-app.sh debug first)" >&2; exit 2; }

ID="${SIGN_DEV_IDENTITY:-}"
if [ -z "$ID" ]; then
  # First valid "Apple Development" identity, by SHA-1 (names can be duplicated when a certificate was renewed).
  ID="$(security find-identity -v -p codesigning | awk '/"Apple Development: /{print $2; exit}')"
fi
[ -n "$ID" ] || { echo "no Apple Development signing identity in the keychain" >&2; exit 1; }

# Same order and options as scripts/make-app.sh: inside out, hardened runtime, the app with its entitlements.
sign() { codesign --force --sign "$ID" --options runtime "$@" 2>&1 | grep -v 'replacing existing signature' || true; }
FW="$APP/Contents/Frameworks/Sparkle.framework/Versions/B"
if [ -d "$FW" ]; then
  sign "$FW/XPCServices/Installer.xpc"
  sign --preserve-metadata=entitlements "$FW/XPCServices/Downloader.xpc"
  sign "$FW/Autoupdate"
  sign "$FW/Updater.app"
  sign "$APP/Contents/Frameworks/Sparkle.framework"
fi
sign --entitlements "$ROOT/packaging/Entitlements.plist" "$APP"
codesign --verify --deep --strict "$APP"
codesign -dr - "$APP" 2>&1 | sed -n 's/^designated => /signed: /p'
