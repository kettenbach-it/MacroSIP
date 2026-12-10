// Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
// SPDX-License-Identifier: GPL-2.0-or-later

import SwiftUI
import MacroSIPCore

/// Fork #23: Settings › General › "Clicking the menu bar icon".
struct MenuBarClickRow: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        FormRow(label: L.menuBarClickLabel, help: L.menuBarClickHelp) {
            Picker("", selection: model.binding(\.general.menuBarClick)) {
                Text(L.menuBarClickMenu).tag(MenuBarClick.menu)
                Text(L.menuBarClickWindow).tag(MenuBarClick.window)
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .fixedSize()
        }
    }
}
