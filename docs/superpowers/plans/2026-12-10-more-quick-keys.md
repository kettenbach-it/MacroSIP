# More Quick Keys and Menu Bar Click Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A setting for 12–36 quick keys with a tall bottom strip (#3), and a setting that makes a left click on the menu bar icon show/hide the main window (#23).

**Architecture:** Core gets a stored `slots` on `QuickKeysSettings` and a `MenuBarClick` setting in `GeneralSettings`, both decoded tolerantly; the logic lives in fork-only files, HSMM's files get one-line hooks. The app reads `slots` for the panel, the settings table and the strip height.

**Tech Stack:** Swift 6, SwiftUI/AppKit, Swift Testing, SwiftPM (Command Line Tools).

**Spec:** `docs/superpowers/specs/2026-12-10-more-quick-keys-design.md`

## Global Constraints

- Fork only: new code in new files; HSMM's files get one-line hooks (a stored property and its decode line count as hooks).
- Every new file and identifier goes into the lists in `scripts/upstream-check.sh`.
- All UI text through `L` (new entries at the end of `enum L`), in `en.lproj` and `ru.lproj`; `scripts/check-strings.sh` green.
- `@Local` instead of `@State`. Tests with `scripts/test.sh`, never bare `swift test`.
- Settings decode tolerantly: missing or broken fields fall back to the default.
- Slot choices exactly `[12, 18, 24, 30, 36]`; default 12; `maxKeys` 36.
- Never mention the product name in code, docs, commits or the PR.

## Review Focus

- Stored keys > chosen slots (old file edited by hand, or 30 keys with `slots` missing): slots rise to the next choice, no key is lost — test in Task 1.
- Slot picker set below the number of keys: choices below are disabled, the setter clamps — test in Task 2.
- Strip on a small screen (13-inch, visible height ~900 pt): height capped, it scrolls, the window never exceeds the screen — test in Task 2.
- Strip with the default 12 slots now shows all 12 (4 rows, 160 pt) instead of 92 pt: intended (user's complaint), the self-test value changes — Task 2.
- Menu bar `.window` during a call, and with the main window closed (no `mainWindow`): click shows it; right click still opens the menu — check in Task 3.

---

### Task 1: Core — slot count on QuickKeysSettings (#3)

**Files:**
- Create: `Sources/MacroSIPCore/Model/QuickKeySlots.swift`
- Modify: `Sources/MacroSIPCore/Model/QuickKey.swift` (`maxKeys` → 36; stored `public var slots: Int`; one line in `init(show:pickupCode:keys:)`, one in `init(from:)`; `add` guards `keys.count < slots`)
- Test: `Tests/MacroSIPCoreTests/QuickKeySlotsTests.swift`

**Interfaces:**
- Produces: `QuickKeysSettings.slotChoices: [Int]` (= `[12, 18, 24, 30, 36]`), `QuickKeysSettings.defaultSlots = 12`,
  `static func clampedSlots(_ raw: Int?, keyCount: Int) -> Int` (smallest choice ≥ max(raw ?? 12, keyCount); a raw
  value that is no choice rounds up; above 36 → 36), `var slots: Int`.

- [ ] **Step 1: Write the failing tests** in `QuickKeySlotsTests` (`@Suite("Quick key slots")`):
  - `missingSlotsDecodesAsTwelve`: `{"quickKeys":{"keys":[]}}` → `slots == 12`.
  - `slotsRoundTrip`: slots 30 encodes and decodes as 30.
  - `slotsNeverBelowStoredKeys`: JSON with 20 keys and no `slots` → 24; with `"slots":12` → 24.
  - `oddAndOutOfRangeValues`: `clampedSlots(13, keyCount: 0) == 18`, `clampedSlots(5, keyCount: 0) == 12`, `clampedSlots(99, keyCount: 0) == 36`, `clampedSlots(nil, keyCount: 40) == 36`.
  - `addRespectsSlots`: with `slots = 18`, 18 adds succeed, the 19th returns false; `maxKeys == 36`.
- [ ] **Step 2: Run** `scripts/test.sh --filter QuickKeySlotsTests` — expected FAIL (`slots` unknown).
- [ ] **Step 3: Implement** `clampedSlots` and the constants in `QuickKeySlots.swift` (extension of `QuickKeysSettings`), then the hooks in `QuickKey.swift`: `slots = Self.clampedSlots(nil, keyCount: keys.count)` in the memberwise init, `slots = Self.clampedSlots(try? c.decodeIfPresent(Int.self, forKey: .slots) ?? nil, keyCount: keys.count)` in `init(from:)`.
- [ ] **Step 4: Run** `scripts/test.sh --filter "QuickKeySlotsTests|QuickKeyTests"` — expected PASS (the existing `listIsCappedAtTwelve` still holds with the default 12 slots).
- [ ] **Step 5: Commit** `git commit -m "Quick keys: a slot count from 12 to 36 in the settings (#3)"`

### Task 2: App — panel, strip height and settings pane (#3)

**Files:**
- Create: `Sources/MacroSIPApp/Model/AppModel+QuickKeySlots.swift`, `Sources/MacroSIPApp/Views/QuickKeys/QuickKeySlotsPicker.swift`, `Sources/MacroSIPApp/Model/DemoState+QuickKeySlots.swift`
- Modify (hooks): `Views/QuickKeys/QuickKeysPanel.swift` (empty slots up to `model.quickKeySlots` in both placements; dock height from `model.quickKeyDockHeight`), `Views/Settings/QuickKeysPane.swift` (table rows `0..<model.quickKeySlots`, add/guard against `quickKeySlots`, count label, picker row, shortcuts note), `Model/DemoState+QuickKeys.swift` (call the new checks; the bottom-panel size check uses `QuickKeysPanel.dockHeight(slots: 12, …)`), `Model/DemoState.swift` (demo states `quick-keys-36` and `quick-keys-36-bottom`), `Model/Strings.swift`, `Resources/en.lproj` + `ru.lproj` `Localizable.strings` and `.stringsdict`
- Test: self-test checks in `DemoState+QuickKeySlots.swift`

**Interfaces:**
- Consumes: Task 1's `slots`, `slotChoices`, `clampedSlots`.
- Produces: `AppModel.quickKeySlots: Int`; `AppModel.setQuickKeySlots(_ n: Int)` (clamps via `clampedSlots(n, keyCount:)`);
  `static func QuickKeysPanel.dockHeight(slots: Int, screenVisibleHeight: CGFloat) -> CGFloat`
  = `max(92, min(32 + ceil(slots/3) × 32, screenVisibleHeight − 520 − 32))`;
  `AppModel.quickKeyDockHeight: CGFloat` (the window's screen, else `NSScreen.main`, else 900).
- Strings (key → English / Russian):
  `quickkeys.slots.label` "Number of keys" / "Количество клавиш";
  `quickkeys.count.of` "%1$lld of %2$lld keys" (stringsdict on the first number; ru one/few/many/other: "%1$lld из %2$lld клавиши/клавиш…");
  `quickkeys.shortcuts.note2` "⌘1–⌘9 press keys 1–9 when MacroSIP is frontmost, even with the panel hidden, in list order. The other keys are click-only." / "⌘1–⌘9 нажимают клавиши 1–9, когда MacroSIP на переднем плане, даже при скрытой панели, по порядку списка. Остальные клавиши — только щелчком."

- [ ] **Step 1: Write the failing self-test checks** (`quickKeySlotsSelftest(model:check:)`, called at the end of `quickKeysSelftest`):
  - `QuickKeysPanel.dockHeight(slots: 12, screenVisibleHeight: 1400) == 160`; `(36, 1400) == 416`; `(36, 900) == 348`; `(12, 500) == 92`.
  - With 20 keys stored, `setQuickKeySlots(12)` leaves `quickKeySlots == 24`.
  - Bottom panel with 36 slots on the test screen: window content height == base + `quickKeyDockHeight` and ≤ the screen's visible height.
- [ ] **Step 2: Run** `swift build` — expected FAIL (`dockHeight(slots:screenVisibleHeight:)` unknown).
- [ ] **Step 3: Implement** the model file, the picker (a `Picker` over `slotChoices`, choices below `clampedSlots(nil, keyCount: keys.count)` disabled), the strings and the hooks listed above.
- [ ] **Step 4: Verify** `scripts/check-strings.sh` green; `scripts/make-app.sh debug`; run `--demo-state selftest` (PASS lines for the new checks, `failures=0`); snapshot `quick-keys-36-bottom` and `quick-keys-36` in en and ru and look at them.
- [ ] **Step 5: Commit** `git commit -m "Quick keys: panel and settings follow the slot count, the bottom strip grows with it (#3)"`

### Task 3: Menu bar click opens the window (#23)

**Files:**
- Create: `Sources/MacroSIPCore/Model/MenuBarClick.swift`, `Sources/MacroSIPApp/Model/AppModel+MenuBarClick.swift`, `Sources/MacroSIPApp/Views/Settings/MenuBarClickRow.swift`, `Tests/MacroSIPCoreTests/MenuBarClickTests.swift`
- Modify (hooks): `Sources/MacroSIPCore/Model/AppSettings.swift` (`GeneralSettings.menuBarClick`: property, init default `.menu`, tolerant decode line), `Platform/StatusItemController.swift` (`clicked`: `if !isRight, model.handleMenuBarLeftClick() { return }` before the existing call branch), `Views/Settings/GeneralPane.swift` (`MenuBarClickRow()` in the first group after "Show Dock icon"), `Model/DemoState+QuickKeySlots.swift` (checks), strings files

**Interfaces:**
- Produces: `public enum MenuBarClick: String, Codable, CaseIterable, Sendable { case menu, window }`;
  `GeneralSettings.menuBarClick: MenuBarClick`; `AppModel.handleMenuBarLeftClick() -> Bool` (false for `.menu`;
  for `.window`: `mainWindowIsFrontmost` → `mainWindow?.orderOut(nil)`, else `showMainWindow()`; returns true).
- Strings: `settings.general.menuBarClick` "Clicking the menu bar icon" / "Щелчок по значку в строке меню";
  `settings.general.menuBarClick.menu` "Shows the menu" / "Показывает меню";
  `settings.general.menuBarClick.window` "Opens the window" / "Открывает окно";
  `settings.general.menuBarClick.help` "Right-click always shows the menu." / "Правый щелчок всегда показывает меню."

- [ ] **Step 1: Write the failing tests** `MenuBarClickTests`: missing field → `.menu`; `"menuBarClick":"window"` → `.window`; unknown value `"x"` → `.menu`; round trip.
- [ ] **Step 2: Run** `scripts/test.sh --filter MenuBarClickTests` — expected FAIL.
- [ ] **Step 3: Implement** the enum, the hooks, the model method, the row and the strings.
- [ ] **Step 4: Self-test checks:** `.menu` → `handleMenuBarLeftClick() == false`; `.window` with the window hidden → true and the window visible; again with it frontmost → hidden. Run `scripts/test.sh` (all) and `--demo-state selftest`.
- [ ] **Step 5: Commit** `git commit -m "Menu bar icon: a setting to open and hide the window with a left click (#23)"`

### Task 4: Docs, fork lists, verification, PR

**Files:**
- Modify: `docs/design/SCREENS.md` (11: slots, "Number of keys", tall strip, count label, shortcuts note; 7.1 and 8.1: menu bar click; strings tables), `docs/DEVELOPMENT.md` (demo states, code map line), `FEATURES_NEW.md` (one entry for #3 and #23, upstream: no), `scripts/upstream-check.sh` (files: `QuickKeySlots`, `AppModel+QuickKeySlots`, `QuickKeySlotsPicker`, `DemoState+QuickKeySlots`, `MenuBarClick`, `AppModel+MenuBarClick`, `MenuBarClickRow`, both test files; words: `quickKeySlots`, `slotChoices`, `menuBarClick`, `handleMenuBarLeftClick`)

- [ ] **Step 1:** Update the docs and lists above.
- [ ] **Step 2: Verify:** `swift build` clean, `scripts/test.sh` green, `scripts/check-strings.sh` green, `scripts/selftest-call.sh` PASS, `scripts/upstream-check.sh feature/more-quick-keys` reports this branch as fork-only (expected exit 1 with our files listed).
- [ ] **Step 3: Commit** `git commit -m "Docs: more quick keys and the menu bar click (#3, #23)"`
- [ ] **Step 4:** Push, open the PR into the fork's `main` (closes #3, #23), wait for CI (check each job's result, not only the exit code); the user tests the real app with own keys before merging.
