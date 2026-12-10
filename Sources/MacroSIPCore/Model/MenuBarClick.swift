// Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
// SPDX-License-Identifier: GPL-2.0-or-later

/// Fork #23: what a left click on the menu bar icon does (Settings › General). A right click always shows the menu.
public enum MenuBarClick: String, Codable, CaseIterable, Sendable {
    /// Shows the menu (the default, HSMM's behaviour).
    case menu
    /// Shows the main window; a second click while it is frontmost hides it.
    case window
}
