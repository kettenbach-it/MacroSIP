// Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
// SPDX-License-Identifier: GPL-2.0-or-later

import SwiftUI
import MacroSIPCore

/// Settings › Accounts: a pencil at the end of every account row that opens the account editor (double-click and
/// Return still work). Fork: double-click alone was not discoverable.
struct AccountEditButton: View {
    static let width: CGFloat = 22
    @Environment(AppModel.self) private var model
    let account: AccountConfig
    var selected = false
    @Local private var hovering = false

    var body: some View {
        Button {
            model.settingsSelectedAccount = account.id
            model.settingsEditor = AccountEditorRequest(accountID: account.id)
        } label: {
            Image(systemName: "pencil")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(selected ? Color.white : (hovering ? Color.accentColor : Theme.label2))
                .frame(width: Self.width, height: 22)
                .background(RoundedRectangle(cornerRadius: 5).fill(hovering ? (selected ? Color.white.opacity(0.2) : Theme.fill2) : Color.clear))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(L.accountEditHelp(account.displayName))
        .accessibilityLabel(L.accountEditHelp(account.displayName))
    }
}
