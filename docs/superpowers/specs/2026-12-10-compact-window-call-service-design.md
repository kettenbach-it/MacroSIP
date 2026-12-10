# Compact window and "Call with MacroSIP" (#8)

Fork only · discussed with the user on 2026-12-10 (the app as a narrow strip at the screen edge; right-click a number
in the browser and call it). Widgets, Control Center and App Intents stay out (#26, build hurdles).

## A · Compact window
- An optional mode of the main window (not a second window): `GeneralSettings.compactWindow` (default off, tolerant
  decoding). Switched with View › Compact Window (⌥⌘K), a button in the status bar, and Settings › General.
- Content, 280 pt wide: account row and number field (with the contact and directory suggestions, Return calls), a
  call bar while a call is live (name, duration, mute, hold, end), then **Quick keys** (two columns, BLF lamps,
  ⌘1–⌘9 as before) and **Favorites** (favourite contacts with their presence dot; a click calls the default number),
  then the status bar. No dial pad, no tabs. The incoming call keeps its floating window.
- Height: resizable by the user (at least 420 pt); switching to compact sets it to the screen height minus 60 pt, at
  most 760 pt. The quick keys panel (Right/Bottom) is not shown in compact mode; its keys are in the window.
- The menu bar click setting (#23) shows and hides the compact window like the full one.

## B · Service "Call with MacroSIP"
- macOS service (`NSServices` in Info.plist, `NSApp.servicesProvider`): select a number in any app (Chrome, Safari,
  Mail, PDFs), right-click › Services › **Call with MacroSIP**; a keyboard shortcut can be assigned in System
  Settings › Keyboard › Keyboard Shortcuts › Services.
- The selection is normalised (`ServiceNumber.normalize`): `tel:` stripped, `sip:` kept, "(0)" after a country code
  dropped, only digits, a leading +, * and # kept; fewer than two digits is refused with a message. The call starts
  from the default outgoing account and the main window comes forward.
- Menu title localised via `ServicesMenu.strings` (en, ru).

## Approaches
A second, separate mini window was considered; a mode of the main window keeps one window to place, one set of
shortcuts and the existing menu bar behaviour. A Chrome extension was considered for B; the service works in every
app without extra software and can be bound to a key; the extension can follow if auto-detecting numbers on pages
becomes important.
