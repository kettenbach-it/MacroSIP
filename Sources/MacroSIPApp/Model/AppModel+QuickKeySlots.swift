// Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
// SPDX-License-Identifier: GPL-2.0-or-later

import AppKit
import MacroSIPCore

/// Fork #3: the number of quick key slots and the height of the bottom strip.
extension AppModel {
    var quickKeySlots: Int { settings.quickKeys.slots }

    /// Sets the slot count; never below what the stored keys need.
    func setQuickKeySlots(_ n: Int) {
        updateSettings { $0.quickKeys.slots = QuickKeysSettings.clampedSlots(n, keyCount: $0.quickKeys.keys.count) }
    }

    /// Height of the bottom strip on the main window's screen (else the main screen; 900 pt without any).
    var quickKeyDockHeight: CGFloat {
        _ = quickKeyScreenTick      // observed: a screen change re-evaluates the height
        let screen = mainWindow?.screen ?? NSScreen.main
        return QuickKeysPanel.stripHeight(slots: quickKeySlots, screenVisibleHeight: screen?.visibleFrame.height ?? 900)
    }

    /// After the strip changed the window's height: move the window up so its bottom stays on the screen.
    func keepMainWindowOnScreen() {
        guard let window = mainWindow, let visible = window.screen?.visibleFrame else { return }
        var frame = window.frame
        if frame.minY < visible.minY {
            frame.origin.y = min(visible.minY, visible.maxY - frame.height)
            window.setFrameOrigin(frame.origin)
        }
    }
}

extension QuickKeysPanel {
    /// The bottom strip: header and padding (32 pt) plus 32 pt per row of three keys; at least the old 92 pt, at
    /// most what the screen leaves under the 520 pt main column and the title bar (32 pt). Beyond that it scrolls.
    static func stripHeight(slots: Int, screenVisibleHeight: CGFloat) -> CGFloat {
        let rows = CGFloat((slots + 2) / 3)
        return max(dockHeight, min(32 + rows * 32, screenVisibleHeight - 520 - 32))
    }
}
