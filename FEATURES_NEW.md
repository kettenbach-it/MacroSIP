# New in this fork

What `kettenbach-it/MacroSIP` adds to [HSMM/MacroSIP](https://github.com/HSMM/MacroSIP) (base: 26.3.2).
Newest first. Every entry names the fork issue and pull request; "Upstream" says whether it was offered to HSMM.
Add an entry with every feature or fix merged into `main`.

## Features

### Third-party license notices in the app
Fork #36, PR #39 · Upstream: no (fork only)

- The app carries the license texts of everything it links (PJSIP, OpenSSL, Opus, Sparkle and PJSIP's bundled
  libsrtp, WebRTC AEC, Speex, GSM, libresample, iLBC, G.722.1), written at build time from the pinned sources;
  About › "Third-party licenses" and Help › Third-Party Licenses open them. Required before distributing binaries.


### Compact window: a Contacts tab
Fork #37, PR #38 · Upstream: no (fork only)

- The compact window has two tabs: **Keys & Favorites** (quick keys with BLF lamps, favourite contacts) and
  **Contacts** (the full contact list with search and presence).

### Shortcuts, Spotlight and Siri (App Intents)
Fork #26, PR #35 · Upstream: no (fork only)

- Actions in the Shortcuts app: **Call Contact** (favourites first), **Call Number**, **Call Back Last Caller**,
  **Set Do Not Disturb**, **Show Compact Window**; Spotlight and Siri phrases such as "Call Jasmin with MacroSIP",
  "Call back with MacroSIP", "Do Not Disturb in MacroSIP".
- Built without an Xcode project: `scripts/make-appintents.sh` writes `Metadata.appintents` into the bundle.
  English titles for now.

### Accounts list: a pencil to edit each account
Fork #33, PR #34 · Upstream: no (fork only)

- Settings › Accounts shows a pencil at the end of every row that opens the account editor; double-click still works.
- Quantum-safe accounts carry the orbit glyph after their name (accent when connected with ML-KEM, grey when
  "Post-quantum only" is set but not connected).

### Compact window and "Call with MacroSIP"
Fork #8, PR #32 · Upstream: no (fork only)

- **Compact window** (View › Compact Window, ⌥⌘K, status bar button, Settings › General): a 280 pt strip with the
  number field, the call bar, quick keys in two columns with BLF lamps and the favourite contacts with presence;
  no dial pad, no tabs. Height adjustable, preset to the screen height (at most 760 pt).
- **Service "Call with MacroSIP"**: select a number in any app (browser, Mail, PDF), right-click › Services; a
  keyboard shortcut can be assigned in System Settings. The number is cleaned up ("+49 (0) 611 / 94 58-649" ->
  +496119458649).
- Docs: SCREENS.md 10a.

### Quantum-safe calls shown prominently; hold music from the PBX
Fork #29, #30, PR #31 · Upstream: no (fork only)

- A call is **quantum-safe** when SRTP is active and its account's TLS connection uses an ML-KEM key exchange (the
  SRTP keys travel inside it). The call screen says **Quantum-safe call with** above the avatar, electrons orbit the
  avatar, and "To the PBX · not end-to-end" replaces the SRTP chip (tooltip with TLS version, group and cipher); the incoming call shows
  the glyph after the account; the call log marks quantum-safe calls.
- Hold music **From the PBX** (was "Off"): MacroSIP sends nothing on hold and the PBX plays its own music; default for
  new installations.
- Docs: SCREENS.md 3, 5, 6.1, 8.3.

### Up to 36 quick keys, a full-height strip, and a menu bar click that opens the window
Fork #3, #23, PR #25 · Upstream: no (fork only)

- Settings › Quick keys › **Number of keys**: 12, 18, 24, 30 or 36 (default 12). Panel and key table show that many slots.
- Panel **Bottom** is a strip as tall as its rows (three keys per row), up to the screen height, then it scrolls:
  the app works as a narrow full-height strip at the screen edge. With the default 12 keys all 12 are visible.
- Settings › General › **Clicking the menu bar icon**: "Shows the menu" (default) or "Opens the window"; then a
  second click hides the window again and right-click shows the menu.
- Docs: SCREENS.md 7.1, 8.1 and 11.

### Forward a ringing call (SIP 302)
Fork #1, PR #21 · Upstream: no (fork only)

- A **Forward** button below the answer buttons, in the floating incoming window, in the main window and while on a call.
- The menu offers the recent forward targets, the quick keys (BLF) with a number and the favourite contacts;
  **Other…** opens a popover with a free target and contact suggestions.
- The call is not answered here: MacroSIP replies 302 Moved Temporarily with the target as Contact, and the PBX calls the target.
- The call log keeps the call as incoming with the note "Forwarded to …", not as missed.
- Docs: SCREENS.md 6.7, ENGINE.md "Forwarding a ringing call".

### Post-quantum status, ML-KEM group order and post-quantum only mode
Fork #11, #12, #13, PR #15 · Upstream: no (fork only)

- **Status glyph** per account (orbit glyph): post-quantum key exchange active / classical TLS only / no TLS,
  in the account menu and the menu bar, with the negotiated key exchange per account.
- **Group order:** post-quantum hybrids first (SecP384r1MLKEM1024, X25519MLKEM768, then MLKEM1024 and the classical groups);
  pjproject patches 0002 (TLS group list) and 0003 (16 pjsua transports).
- **Post-quantum only** mode, per account or for all TLS accounts ("Make PQC Safe…"):
  TLS 1.3 with ML-KEM groups and AES-256 SRTP, otherwise no connection.
- Verified against Asterisk 22: TLS 1.3 with SecP384r1MLKEM1024, SRTP AES_256_CM_HMAC_SHA1_80.

### SIP over TLS 1.3 with X25519MLKEM768
Fork #5, PR #10 · Upstream: no (fork only)

- TLS transports offer TLS 1.2 and 1.3; with OpenSSL 3.5 the hybrid post-quantum key exchange X25519MLKEM768 is negotiated
  when the server supports it. With SDES the SRTP keys travel inside this TLS connection.

## Fixes

### G.722.1 is not built
Fork #40, PR #41 · Upstream: no (fork only)

- G.722.1 (Siren7/14) is Polycom's all-rights-reserved reference code that needs a license agreement; the fork no
  longer builds or offers it (ADR 0015). Wideband stays with Opus, G.722 and Speex.

### Headset buttons never trigger the Input Monitoring prompt by surprise
Fork #27, PR #28 · Upstream: no (fork only; the cause was explained in HSMM/MacroSIP#22)

- A headset that macOS counts as keyboard-like (Keyboard or Keypad collection, or Consumer Control without a Telephony
  collection) is opened only once
  Input Monitoring is granted; until then Settings › Audio shows "Allow…" (or "Open System Settings…" after a denial),
  the only place that triggers the system prompt. Devices with only telephony collections open as before.
- Docs: README, SCREENS.md 8.3, DEVELOPMENT.md (headset buttons).

### Calls answered on another device are not missed
Fork #4, PR #16 · Upstream: HSMM/MacroSIP#19

- A CANCEL with `Reason: SIP;cause=200` (RFC 3326) ends the call as "Answered on another device", not as a missed call:
  no red row, no missed badge. Docs: ENGINE.md "Calls answered elsewhere".

### Presence updates lost while PJSIP holds the PJSUA mutex
Fork #17, PR #18 · Upstream: HSMM/MacroSIP#20

- When `pjsua_buddy_get_info` times out on the PJSUA mutex (for example while the audio device opens), the engine reads
  the buddy again (5 tries, 100 ms apart) instead of dropping the update.

### Headset buttons: each device gets its own IOHIDDevice
Fork #2, PR #6 · Upstream: HSMM/MacroSIP#18

- Button presses of USB/HID headsets arrive again; devices are opened one by one with their own device object.

## Development and tests

### Copyright headers in the fork's own files
Upstream: no (fork only)

- Every fork-only source file starts with `Copyright © 2026 Volker Kettenbach (ktnbch)` and
  `SPDX-License-Identifier: GPL-2.0-or-later`, so the fork's own code stays identifiable (and licensable by its author)
  next to HSMM's.

### scripts/upstream-check.sh
PR #21 · Upstream: no (fork only)

- Run before every pull request to HSMM: fails when the branch has merge commits, changes a fork-only file or adds
  fork-only identifiers or words (lists at the top of the script).
- Upstream-bound branches start at `upstream/main` and are merged into our `main` as they are; fork features live in
  their own files (forward: `Engine+Forward.swift`, `forward.c`, `AppModel+Forward.swift`, `ForwardMenu.swift`) with
  one-line hooks in the shared files.

### Headset buttons: lifecycle tests against a model of IOKit HID
Fork #7, PR #20 · Upstream: no (fork only)

- `HeadsetController<HID>` in Core with the protocol `HeadsetHID`; the app uses IOKit, the tests a model of IOKit (`FakeIOKit`).

### selftest-call.sh uses macOS's /usr/bin/nc
Fork #9, PR #19 · Upstream: HSMM/MacroSIP#21

- The self-test no longer hangs when GNU netcat is first in `PATH`; `SELFTEST_NC` overrides the binary.

### scripts/sign-dev.sh
PR #14 · Upstream: no (fork only)

- Re-signs a local build with an Apple Development identity, so the keychain's "Always Allow" survives rebuilds.
