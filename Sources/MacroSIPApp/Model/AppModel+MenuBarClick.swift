// Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
// SPDX-License-Identifier: GPL-2.0-or-later

import AppKit
import MacroSIPCore

/// Fork #23: a left click on the menu bar icon can show and hide the main window instead of opening the menu.
extension AppModel {
    /// Called for a left click on the menu bar icon. false: the caller goes on as before (menu, or the window during
    /// a call). true: handled here — the frontmost main window is hidden, otherwise it is shown.
    func handleMenuBarLeftClick() -> Bool {
        guard settings.general.menuBarClick == .window else { return false }
        if mainWindowIsFrontmost, let window = mainWindow {
            window.orderOut(nil)
        } else {
            showMainWindow()
        }
        return true
    }
}
