#!/usr/bin/env bash
# Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
# SPDX-License-Identifier: GPL-2.0-or-later
# Fork #36: writes the license texts of everything linked into the app to
# <App>/Contents/Resources/ThirdPartyLicenses.txt, taken from the pinned source tarballs of build-pjsip.sh and from
# Sparkle's package. Distributing the binary (DMG, Homebrew, App Store) requires these notices.
# Usage: scripts/make-licenses.sh <path/to/App.app>
set -euo pipefail
APP="$1"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DL="$ROOT/third_party/downloads"
OUT="$APP/Contents/Resources/ThirdPartyLicenses.txt"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
die() { echo "error: make-licenses: $*" >&2; exit 1; }

tarball() { ls "$DL"/$1-*.tar.gz 2>/dev/null | sort | tail -1; }
PJ="$(tarball pjproject)"; SSL="$(tarball openssl)"; OPUS="$(tarball opus)"
[ -n "$PJ" ] && [ -n "$SSL" ] && [ -n "$OPUS" ] || die "source tarballs missing in $DL (run scripts/build-pjsip.sh)"
SPARKLE_LICENSE="$(find "$ROOT/.build" -path '*Sparkle*' -name LICENSE -not -path '*/checkouts/*/*/*' 2>/dev/null | head -1)"
[ -n "$SPARKLE_LICENSE" ] || die "Sparkle's LICENSE not found under .build (run swift build first)"

ver() { basename "$1" .tar.gz | sed 's/^[a-z]*-//'; }
PJV="pjproject-$(ver "$PJ")"; SSLV="openssl-$(ver "$SSL")"; OPUSV="opus-$(ver "$OPUS")"
tar -xzf "$PJ" -C "$TMP" "$PJV/COPYING" "$PJV/third_party/srtp/LICENSE" "$PJV/third_party/webrtc/LICENSE" \
  "$PJV/third_party/webrtc/LICENSE_THIRD_PARTY" "$PJV/third_party/speex/COPYING" "$PJV/third_party/gsm/COPYRIGHT" \
  "$PJV/third_party/resample/COPYING" "$PJV/third_party/g7221/common/defs.h" "$PJV/third_party/ilbc/iLBC_define.h"
tar -xzf "$SSL" -C "$TMP" "$SSLV/LICENSE.txt"
tar -xzf "$OPUS" -C "$TMP" "$OPUSV/COPYING"

# The copyright block at the top of a C source file (first comment).
header() { iconv -f latin1 -t utf-8 < "$1" | LC_ALL=C awk 'NR==1,/\*\//' | sed 's/^[*/ ]*//'; }

section() {   # name, version, license, file
  printf '\n\n================================================================================\n%s %s\nLicense: %s\n================================================================================\n\n' "$1" "$2" "$3"
  cat "$4"
}

{
  echo "MacroSIP — third-party software"
  echo
  echo "MacroSIP is free software under the GNU General Public License, version 2 or (at your option) any later"
  echo "version (GPL-2.0-or-later). Its source code: https://github.com/kettenbach-it/MacroSIP (fork of"
  echo "https://github.com/HSMM/MacroSIP). The app contains the following third-party software, each under its own"
  echo "license, reproduced below."
  echo
  printf '  %-26s %-20s %s\n' "PJSIP $(ver "$PJ")" "GPL-2.0-or-later" "Teluu Ltd."
  printf '  %-26s %-20s %s\n' "OpenSSL $(ver "$SSL")" "Apache-2.0" "The OpenSSL Project Authors"
  printf '  %-26s %-20s %s\n' "Opus $(ver "$OPUS")" "BSD-3-Clause" "Xiph.Org, Skype, Octasic and others"
  printf '  %-26s %-20s %s\n' "Sparkle" "MIT (and others)" "Andy Matuschak, Elgato, Sparkle Project"
  printf '  %-26s %-20s %s\n' "libsrtp (in PJSIP)" "BSD-3-Clause" "Cisco Systems, Inc."
  printf '  %-26s %-20s %s\n' "WebRTC AEC (in PJSIP)" "BSD-3-Clause" "The WebRTC project authors"
  printf '  %-26s %-20s %s\n' "Speex (in PJSIP)" "BSD-3-Clause" "Xiph.Org Foundation and others"
  printf '  %-26s %-20s %s\n' "GSM 06.10 (in PJSIP)" "TU Berlin license" "Jutta Degener, Carsten Bormann"
  printf '  %-26s %-20s %s\n' "libresample (in PJSIP)" "LGPL-2.1" "Dominic Mazzoni"
  printf '  %-26s %-20s %s\n' "iLBC (in PJSIP)" "RFC 3951 code" "The Internet Society"
  printf '  %-26s %-20s %s\n' "G.722.1 (in PJSIP)" "Polycom" "Polycom, Inc."
  section "PJSIP" "$(ver "$PJ")" "GNU General Public License v2 or later" "$TMP/$PJV/COPYING"
  section "OpenSSL" "$(ver "$SSL")" "Apache License 2.0" "$TMP/$SSLV/LICENSE.txt"
  section "Opus" "$(ver "$OPUS")" "BSD-3-Clause" "$TMP/$OPUSV/COPYING"
  section "Sparkle" "" "MIT (see the list of components below)" "$SPARKLE_LICENSE"
  section "libsrtp" "(bundled with PJSIP)" "BSD-3-Clause" "$TMP/$PJV/third_party/srtp/LICENSE"
  section "WebRTC acoustic echo canceller" "(bundled with PJSIP)" "BSD-3-Clause" "$TMP/$PJV/third_party/webrtc/LICENSE"
  section "WebRTC third-party components" "(bundled with PJSIP)" "see below" "$TMP/$PJV/third_party/webrtc/LICENSE_THIRD_PARTY"
  section "Speex" "(bundled with PJSIP)" "BSD-3-Clause" "$TMP/$PJV/third_party/speex/COPYING"
  section "GSM 06.10" "(bundled with PJSIP)" "TU Berlin license" "$TMP/$PJV/third_party/gsm/COPYRIGHT"
  section "libresample" "(bundled with PJSIP)" "GNU Lesser General Public License v2.1" "$TMP/$PJV/third_party/resample/COPYING"
  header "$TMP/$PJV/third_party/ilbc/iLBC_define.h" > "$TMP/ilbc.txt"
  section "iLBC" "(RFC 3951 reference code, bundled with PJSIP)" "see notice" "$TMP/ilbc.txt"
  header "$TMP/$PJV/third_party/g7221/common/defs.h" > "$TMP/g7221.txt"
  section "G.722.1 (Siren7/Siren14)" "(ITU-T reference code, bundled with PJSIP)" "Polycom, Inc.; use requires a license from Polycom" "$TMP/g7221.txt"
} > "$OUT"
echo "    third-party licenses: $(grep -c '^License: ' "$OUT") components, $(wc -c < "$OUT" | tr -d ' ') bytes"
