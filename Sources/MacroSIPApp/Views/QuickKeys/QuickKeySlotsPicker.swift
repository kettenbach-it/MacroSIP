// Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
// SPDX-License-Identifier: GPL-2.0-or-later

import SwiftUI
import MacroSIPCore

/// Fork #3: Settings › Quick keys › Number of keys. Sizes below what the stored keys need are disabled.
struct QuickKeySlotsRow: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let least = QuickKeysSettings.clampedSlots(nil, keyCount: model.settings.quickKeys.keys.count)
        FormRow(label: L.quickKeysSlotsLabel) {
            Picker("", selection: Binding(get: { model.quickKeySlots }, set: { model.setQuickKeySlots($0) })) {
                ForEach(QuickKeysSettings.slotChoices, id: \.self) { n in
                    Text(verbatim: "\(n)").tag(n).disabled(n < least)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .frame(width: 80)
        }
    }
}
