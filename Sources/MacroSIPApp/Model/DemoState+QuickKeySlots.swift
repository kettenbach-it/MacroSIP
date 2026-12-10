// Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
// SPDX-License-Identifier: GPL-2.0-or-later

#if DEBUG
import AppKit
import MacroSIPCore

/// Fork #3: demo states and self-test checks for the quick key slot count and the tall bottom strip.
extension DemoState {
    /// `quick-keys-36` / `quick-keys-36-bottom`: 30 keys in 36 slots, the first 14 with BLF, one ringing.
    @MainActor
    static func quickKeys36Demo(_ model: AppModel, bottom: Bool) async {
        let names = ["Reception", DemoPeople.alesia, DemoPeople.andrei, DemoPeople.siarhei, DemoPeople.volha, "Sales", "Support",
                     "Accounts", "Warehouse", "Service desk", "Front door", "Night line", "Conference room", "Sales queue",
                     "Pickup", "Park", "Record", "Voicemail", "Forward on", "Forward off", "Gate", "Garage", "Lights",
                     "Heating", "Alarm", "Intercom", "Lobby", "Kitchen", "Workshop", "Studio"]
        let keys = names.enumerated().map { i, name in
            QuickKey(name: name, number: "\(200 + i)", type: i < 14 ? .smartAttendedTransfer : .call, blf: i < 14)
        }
        if let mock = model.engine as? MockEngine {
            for i in 0..<14 { await mock.pinPresence(user: "\(200 + i)", i % 4 == 1 ? .dnd : .available) }
            await mock.pinPresence(user: "203", .ringing)
        }
        try? await Task.sleep(for: .seconds(1))
        model.updateSettings {
            $0.quickKeys = QuickKeysSettings(show: bottom ? .bottom : .right, keys: keys)
            $0.quickKeys.slots = 36
        }
    }

    @MainActor
    static func quickKeySlotsSelftest(_ model: AppModel, check: (String, Bool, String) -> Void) async {
        func wait(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
        let h = QuickKeysPanel.stripHeight
        check("quick key slots: 12 slots make a 160 pt strip", h(12, 1400) == 160, "\(h(12, 1400))")
        check("quick key slots: 36 slots make a 416 pt strip", h(36, 1400) == 416, "\(h(36, 1400))")
        check("quick key slots: the strip is capped by the screen", h(36, 900) == 348, "\(h(36, 900))")
        check("quick key slots: the strip is never below 92 pt", h(12, 500) == 92, "\(h(12, 500))")

        let saved = model.settings.quickKeys
        model.updateSettings {
            $0.quickKeys = QuickKeysSettings(show: .off, keys: (0..<20).map { QuickKey(name: "K\($0)", number: "\(300 + $0)") })
        }
        model.setQuickKeySlots(12)
        check("quick key slots: never below the stored keys", model.quickKeySlots == 24, "\(model.quickKeySlots)")
        model.setQuickKeySlots(36)
        check("quick key slots: the setter takes a choice", model.quickKeySlots == 36, "\(model.quickKeySlots)")

        func contentSize() -> NSSize { model.mainWindow.map { $0.contentRect(forFrameRect: $0.frame).size } ?? .zero }
        if let window = model.mainWindow {
            model.setQuickKeyPanel(.off)
            await wait(0.8)
            let base = contentSize()
            if let low = window.screen?.visibleFrame {      // the window sits low: showing the strip must lift it
                window.setFrameOrigin(NSPoint(x: window.frame.minX, y: low.minY + 10))
                await wait(0.3)
            }
            model.setQuickKeyPanel(.bottom)
            await wait(0.8)
            let size = contentSize()
            let visible = window.screen?.visibleFrame ?? .zero
            check("quick key slots: the 36-slot strip adds its height", size.height == base.height + model.quickKeyDockHeight,
                  "\(size) \(base) \(model.quickKeyDockHeight)")
            check("quick key slots: the window stays on the screen",
                  window.frame.height <= visible.height && window.frame.minY >= visible.minY - 0.5, "\(window.frame) \(visible)")
            model.setQuickKeyPanel(.off)
            await wait(0.8)
        }
        model.updateSettings { $0.quickKeys = saved }
        await wait(0.2)
        await menuBarClickSelftest(model, check: check)
    }

    /// Fork #23: the menu bar icon's left click with "Shows the menu" and "Opens the window".
    @MainActor
    static func menuBarClickSelftest(_ model: AppModel, check: (String, Bool, String) -> Void) async {
        func wait(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
        let saved = model.settings.general.menuBarClick
        model.updateSettings { $0.general.menuBarClick = .menu }
        check("menu bar click: \"Shows the menu\" leaves the click to the menu", model.handleMenuBarLeftClick() == false, "")
        model.updateSettings { $0.general.menuBarClick = .window }
        if let window = model.mainWindow {
            window.orderOut(nil)
            await wait(0.4)
            let shown = model.handleMenuBarLeftClick()
            await wait(0.6)
            check("menu bar click: a click shows the hidden window", shown && window.isVisible, "visible=\(window.isVisible)")
            if model.mainWindowIsFrontmost {
                let hid = model.handleMenuBarLeftClick()
                await wait(0.4)
                check("menu bar click: a second click hides the frontmost window", hid && !window.isVisible, "visible=\(window.isVisible)")
            } else {
                check("menu bar click: the shown window is frontmost", false, "app active=\(NSApp.isActive)")
            }
            model.showMainWindow()
            await wait(0.4)
        }
        model.updateSettings { $0.general.menuBarClick = saved }
    }
}
#endif
