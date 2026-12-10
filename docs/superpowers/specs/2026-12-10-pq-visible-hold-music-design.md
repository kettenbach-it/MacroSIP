# Post-quantum protection shown prominently (#29) and hold music from the PBX (#30)

Fork only · decided with the user on 2026-12-10.

## #29 Quantum-safe calls
A call is **quantum-safe** when its account's SIP connection is TLS with an ML-KEM key exchange
(`ConnectionSecurity.level == .postQuantum`) **and** the call uses SRTP (`CallInfo.isSecure`): the SDES keys travel
inside that TLS connection. Protection is per hop (to the PBX), not end to end; the tooltip says so.

- **Call screen (5):** the "🔒 SRTP" chip becomes "Quantum-safe" with the orbit glyph, whose electron circles slowly
  (static with Reduce Motion). Tooltip: the connection summary (TLS 1.3 · group · cipher) + SRTP + the per-hop note.
  Classical TLS keeps the SRTP chip.
- **Incoming call (6):** the orbit glyph after the account eyebrow when the account is post-quantum.
- **Call log:** new entries store `postQuantum: true` when the call was quantum-safe at any time while live; the row
  shows a small orbit glyph after the account. Older entries have no field.
- Already there: glyph per account in the status bar and the menu bar (PR #15).

## #30 Hold music
- "Off" is shown as **From the PBX** with the footer "The PBX plays its own music on hold, if it has one; otherwise
  the caller hears silence." Technically unchanged (`HoldMusic.off`: the app sends nothing while the PBX is told
  `sendonly`).
- Default for new installations: From the PBX (`AudioSettings()`); a settings file whose audio group lacks `holdMusic`
  keeps decoding as Built-in, so existing installations do not change (a file without any audio group gets the new default).
- Verify with a real call against our Asterisk what the caller hears with each option.

## Approaches
Per-call security from the engine (negotiated SRTP suite per call) was considered; the account's TLS state plus
`isSecure` is what the app already has and is exact for SDES over TLS. Chosen: the latter.

## Fork hygiene
New code in fork files (`AppModel+PostQuantumCalls.swift`, `PostQuantumChip.swift`, tests); one-line hooks in
CallPanelView, IncomingCallContent, CallLogView, AudioPane, AppModel(+Engine), CallLogEntry, AppSettings; strings at
the end of `enum L`; lists in `scripts/upstream-check.sh`; SCREENS.md 5, 6, 8.3 and call log; FEATURES_NEW.md.
