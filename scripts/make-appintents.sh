#!/usr/bin/env bash
# Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
# SPDX-License-Identifier: GPL-2.0-or-later
# Fork #26: writes Metadata.appintents into the app bundle, so macOS sees the App Intents (Shortcuts, Spotlight,
# Siri). Xcode does this in its build; SwiftPM compiles the constant values but does not run the processor.
# Usage: scripts/make-appintents.sh <debug|release> <path/to/App.app>
# Skips with a warning when the processor (Xcode) or the compiler's constant values are missing (Command Line Tools).
set -euo pipefail
CONFIG="$1"; APP="$2"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
warn() { echo "warning: App Intents metadata skipped: $*" >&2; exit 0; }

PROCESSOR="$(xcrun --find appintentsmetadataprocessor 2>/dev/null)" || warn "appintentsmetadataprocessor not found (needs Xcode)"
case "$CONFIG" in debug) CFG=Debug ;; *) CFG=Release ;; esac
# The newest object directory of the app module for this configuration (any architecture: the metadata is the same).
# Debug writes one .swiftconstvalues per file; release (whole-module) one MacroSIPApp-primary.swiftconstvalues.
MARKER="$(find "$ROOT/.build" -path "*/$CFG/*" -path "*MacroSIPApp*" -name '*.swiftconstvalues' -print0 2>/dev/null \
  | xargs -0 grep -l CallContactIntent 2>/dev/null | xargs ls -t 2>/dev/null | head -1)"
[ -n "$MARKER" ] || warn "no Swift constant values with the intents for MacroSIPApp ($CFG)"
OBJ="$(dirname "$MARKER")"
ARCH="$(basename "$OBJ")"

TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
ls "$OBJ"/*.swiftconstvalues > "$TMP/consts.txt"
find "$ROOT/Sources/MacroSIPApp" -name '*.swift' > "$TMP/sources.txt"
TOOLCHAIN="$(dirname "$(dirname "$(dirname "$(xcrun --find swiftc)")")")"
XCODE_BUILD="$(xcodebuild -version 2>/dev/null | awk '/Build version/ {print $3}')"
"$PROCESSOR" --output "$TMP/out" --toolchain-dir "$TOOLCHAIN" --module-name MacroSIPApp \
  --sdk-root "$(xcrun --show-sdk-path)" --xcode-version "${XCODE_BUILD:-0}" --platform-family macOS \
  --deployment-target 14.0 --target-triple "$ARCH-apple-macos14.0" \
  --source-file-list "$TMP/sources.txt" --swift-const-vals-list "$TMP/consts.txt" \
  --binary-file "$APP/Contents/MacOS/$(basename "$APP" .app)" --no-app-shortcuts-localization --force >/dev/null 2>"$TMP/log" \
  || { cat "$TMP/log" >&2; warn "the processor failed"; }
[ -d "$TMP/out/Metadata.appintents" ] || warn "the processor wrote no Metadata.appintents"
rm -rf "$APP/Contents/Resources/Metadata.appintents"
cp -R "$TMP/out/Metadata.appintents" "$APP/Contents/Resources/"
echo "    App Intents: $(python3 -c "import json,sys; d=json.load(open(sys.argv[1])); print(len(d['actions']), 'actions,', len(d['autoShortcuts']), 'app shortcuts')" "$APP/Contents/Resources/Metadata.appintents/extract.actionsdata")"
