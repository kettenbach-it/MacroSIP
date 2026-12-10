# More quick keys and a menu bar click that opens the window

Fork issues #3 and #23 · fork only (not offered to HSMM) · decided 2026-12-10 after a throwaway prototype.

## Intent

All 12 quick keys are in use on our Macs; desk phones had many more (BLF, speed dial, call forwarding, home
automation). The app should work as a narrow strip at the right screen edge, full height, like the chat tools of old
(ICQ): many BLF lamps visible at once, brought up and put away with one click on the menu bar icon.

## Goals

- The number of quick keys is a setting: 12, 18, 24, 30 or 36 (default 12, so nothing changes for existing data).
- Panel "Bottom" becomes a tall strip: as high as its rows need, at most what the screen leaves; then it scrolls.
- A setting makes a left click on the menu bar icon open the main window; a second click hides it again.

## Non-goals

- No change to panel "Right" (220 pt column, 520 pt high, scrolls as today).
- No more shortcuts: ⌘1–⌘9 stay for keys 1–9; the others are click-only.
- No key pages, groups or tabs (desk phone "layers").
- No new languages here (fork #22).

## Anti-goals

- Dozens of dashed "Add…" rows that push the real keys out of sight in a small configuration.
- A window taller than the screen.
- Changing behaviour for anyone who does not touch the new settings. One intended exception: panel "Bottom" with
  the default 12 slots now shows all 12 keys (160 pt instead of 92 pt), because 6 visible keys and scrolling was the
  complaint.

## Approaches considered

1. **Scroll only** (raise the limit, both panels scroll): smallest change, but most lamps are out of sight; the 92 pt
   bottom strip showed only 6 keys. Rejected.
2. **Wider side panel with two columns**: up to 24 keys without scrolling, but the window grows to ~560+ pt wide,
   against the narrow-strip idea. Rejected.
3. **Tall bottom strip** (chosen): 3 columns under the 340 pt main column, height from the number of slots. Tried in the
   prototype with 30 keys in 36 slots; all fit on a large display, on a 13-inch Air the last rows scroll. Names are cut
   at ~15 characters; number and type stay in the tooltip. Approved by the user.

## Design

### Number of keys (#3)

- `QuickKeysSettings.maxKeys` becomes 36 (the hard limit); a new stored `slots: Int` (12, 18, 24, 30, 36) is the
  chosen size. Decoding: missing → 12; clamped to 12…36 and never below the number of stored keys (rounded up to the
  next choice). `add` refuses when `keys.count >= slots`; `normalize` still caps at `maxKeys`.
- Settings › Quick keys: a popup "Number of keys" in the panel group (choices below the current key count are
  disabled). The key table shows `slots` rows; the count label reads "%lld of %lld keys"; the shortcuts note no
  longer names "10–12".
- Panel: both placements show the keys plus empty dashed slots up to `slots`.
- Bottom strip height: header + rows × 32 pt (rows = slots / 3), at least today's 92 pt, at most the visible height of
  the window's screen minus the 520 pt main column and the title bar; it scrolls beyond that. Recomputed when the
  slot count changes or the window moves to another screen.

### Menu bar click (#23)

- New general setting `menuBarClick`: `.menu` (default, today's behaviour) or `.window`.
- `.window`: left click shows the main window (as "Show MacroSIP"); if the main window is already frontmost the click
  hides it (`orderOut`). Right click or Control-click shows the menu. During a call the left click behaves the same
  (show / hide).
- Settings › General: a row "Clicking the menu bar icon" with a popup "Shows the menu / Opens the window".

### Fork hygiene

- New code in fork files: `AppModel+QuickKeySlots.swift` (strip height, slot choices, setter), `MenuBarClick.swift`
  (setting type + click handling) and the tests; one-line hooks in HSMM's files (`QuickKey.swift`, `QuickKeysPanel`,
  `QuickKeysPane`, `GeneralPane`, `StatusItemController`, `AppSettings`).
- New strings at the end of `enum L` and the en/ru `.strings`; `scripts/check-strings.sh` green.
- File and identifier names added to `scripts/upstream-check.sh`.
- Docs: SCREENS.md 11 (slots, tall strip), 7.1 and 8.1 (menu bar click), strings tables; `FEATURES_NEW.md` entry.

### Tests

- Core: `slots` decodes (missing, out of range, fewer than stored keys), `add` respects `slots`, round trip.
- Demo self-test: bottom strip height grows with the slot count and is capped by the screen; the menu bar setting
  toggles the window.

## Left to the builder

Exact placement of the new rows in the panes, the demo state names, and how the strip height reacts to screen changes
(notification or recomputation on appear).
