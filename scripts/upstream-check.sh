#!/bin/bash
# Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
# SPDX-License-Identifier: GPL-2.0-or-later
# Fork only: checks that a branch meant for a pull request to HSMM/MacroSIP carries nothing that stays
# in this fork. Run it before every upstream PR.
#
#   scripts/upstream-check.sh [branch]     (default: the current branch)
#
# Compares the branch with upstream/main (fetched first) and fails when
#   - the branch contains merge commits (it should start at upstream/main and hold only its own commits),
#   - it changes a fork-only file (FORK_ONLY_FILES below),
#   - an added line or a commit message matches a fork-only keyword (FORK_ONLY_WORDS below).
# Exit 0 = clean, 1 = findings, 2 = usage or git error.
#
# Keep the lists current: every fork-only feature adds its own files and identifiers here.
set -u

FORK_ONLY_FILES='^(FEATURES_NEW\.md|CLAUDE\.md|NOTICE\.md|TRADEMARKS\.md'\
'|scripts/(sign-dev|upstream-check|make-appintents|make-licenses)\.sh'\
'|docs/adr/0015-drop-g7221\.md'\
'|Sources/MacroSIPApp/Intents/.*'\
'|Sources/MacroSIPApp/Model/DemoState\+(AppIntents|Licenses)\.swift'\
'|Sources/MacroSIPApp/Platform/ThirdPartyLicenses\.swift'\
'|scripts/pjsip-patches/000[23]-'\
'|Sources/CPJSUA/forward\.c'\
'|Sources/MacroSIPCore/Engine/(ConnectionSecurity|Engine\+Security|Engine\+Forward)\.swift'\
'|Sources/MacroSIPCore/Headset/(HeadsetController|HeadsetHID)\.swift'\
'|Sources/MacroSIPApp/Platform/SecurityGlyph\.swift'\
'|Sources/MacroSIPApp/Model/AppModel\+Forward\.swift'\
'|Sources/MacroSIPApp/Views/Incoming/ForwardMenu\.swift'\
'|Sources/MacroSIPCore/Model/(QuickKeySlots|MenuBarClick)\.swift'\
'|Sources/MacroSIPApp/Model/(AppModel\+QuickKeySlots|AppModel\+MenuBarClick|DemoState\+QuickKeySlots)\.swift'\
'|Sources/MacroSIPApp/Views/QuickKeys/(QuickKeySlotsPicker|QuickKeyStripTracker)\.swift'\
'|Sources/MacroSIPApp/Views/Settings/(MenuBarClickRow|HeadsetPermissionRow)\.swift'\
'|Sources/MacroSIPApp/Model/(AppModel\+HeadsetPermission|AppModel\+PostQuantumCalls|DemoState\+QuantumSafe)\.swift'\
'|Sources/MacroSIPApp/Views/Call/PostQuantumChip\.swift'\
'|Sources/MacroSIPCore/Model/ServiceNumber\.swift'\
'|Sources/MacroSIPApp/Model/(AppModel\+CompactWindow|DemoState\+CompactWindow)\.swift'\
'|Sources/MacroSIPApp/Views/Main/CompactWindowView\.swift'\
'|Sources/MacroSIPApp/Platform/CallService\.swift'\
'|Sources/MacroSIPApp/Views/Settings/AccountEditButton\.swift'\
'|packaging/InfoPlist/[a-z]+\.lproj/ServicesMenu\.strings'\
'|docs/superpowers/.*'\
'|Tests/MacroSIPCoreTests/(ConnectionSecurityTests|PostQuantumOnlyTests|HeadsetControllerTests|QuickKeySlotsTests|MenuBarClickTests|PostQuantumCallTests|ServiceNumberTests|CompactWindowSettingTests)\.swift'\
')$'

FORK_ONLY_WORDS='quantum|mlkem|ml-kem|pqc|post-quantum|kettenbach|ktnbch|vicosmo|fork #|fork only|sign-dev'\
'|FEATURES_NEW|upstream-check|cpjsua_call_redirect|forwardPrompt|forwardedNote|ForwardMenu|forwardSections'\
'|SecurityGlyph|ConnectionSecurity|postQuantum|HeadsetController|HeadsetHID'\
'|quickKeySlots|slotChoices|clampedSlots|stripHeight|menuBarClick|MenuBarClick|handleMenuBarLeftClick|quickKeyScreenTick|headsetPermissionWaiting|HeadsetListenAccess|needsInputMonitoring|requestListenAccess|quantumSafe|QuantumSafe|OrbitGlyphView|holdMusicPBX|compactWindow|CompactWindow|compactTab|CompactTab|ServiceNumber|CallService|callNumber|NSServices|QuickKeyStripTracker|SPDX-License-Identifier|AccountEditButton|ThirdPartyLicenses|codecsWidebandNoG7221|disable-g7221|make-licenses|AccountQuantumBadge|accountsFooterEditButton'

cd "$(dirname "$0")/.." || exit 2
branch=${1:-$(git rev-parse --abbrev-ref HEAD)}
git rev-parse --verify -q "$branch" >/dev/null || { echo "upstream-check: no branch '$branch'" >&2; exit 2; }
git remote get-url upstream >/dev/null 2>&1 || { echo "upstream-check: no remote 'upstream' (git remote add upstream https://github.com/HSMM/MacroSIP.git)" >&2; exit 2; }
git fetch -q upstream || { echo "upstream-check: git fetch upstream failed" >&2; exit 2; }
base=upstream/main
range="$base..$branch"
findings=0
fail() { echo "FAIL  $*"; findings=$((findings + 1)); }

echo "upstream-check: $branch against $base ($(git rev-parse --short "$base"))"
echo
echo "Commits that would go to HSMM:"
git log --oneline --no-decorate "$range" | sed 's/^/  /'
[ -n "$(git log --oneline "$range")" ] || { echo "  (none)"; exit 0; }
echo

merges=$(git log --merges --oneline --no-decorate "$range")
[ -z "$merges" ] || fail "merge commits in the branch (rebase it onto $base or cherry-pick the commits):"$'\n'"$(echo "$merges" | sed 's/^/        /')"

if [ "$(git merge-base "$base" "$branch")" != "$(git rev-parse "$base")" ]; then
    echo "note  the branch does not start at the current $base (fine if the PR still merges cleanly)"
fi

files=$(git diff --name-only "$base...$branch")
bad=$(echo "$files" | grep -E "$FORK_ONLY_FILES")
[ -z "$bad" ] || fail "fork-only files changed:"$'\n'"$(echo "$bad" | sed 's/^/        /')"

added=$(git diff -U0 "$base...$branch" | grep -E '^\+' | grep -vE '^\+\+\+ ' | grep -inE "$FORK_ONLY_WORDS")
[ -z "$added" ] || fail "fork-only words in added lines:"$'\n'"$(echo "$added" | cut -c1-160 | sed 's/^/        /')"

msgs=$(git log --format='%h %s%n%b' "$range" | grep -iE "$FORK_ONLY_WORDS")
[ -z "$msgs" ] || fail "fork-only words in commit messages:"$'\n'"$(echo "$msgs" | sed 's/^/        /')"

echo "Files changed: $(echo "$files" | grep -c .)"
if [ "$findings" -eq 0 ]; then
    echo "OK    nothing fork-only found; still read the diff before opening the PR: git diff $base...$branch"
    exit 0
fi
echo "$findings finding(s): do not send this branch upstream as it is."
exit 1
