// Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
// SPDX-License-Identifier: GPL-2.0-or-later

/// Fork #3: the number of quick key slots is a setting (Settings › Quick keys › Number of keys).
extension QuickKeysSettings {
    /// The sizes offered in Settings; the last one is `maxKeys`.
    public static let slotChoices = [12, 18, 24, 30, 36]
    public static let defaultSlots = 12

    /// The smallest choice that holds `max(raw ?? defaultSlots, keyCount)` keys, at most `maxKeys`:
    /// a value that is no choice rounds up, and stored keys are never hidden.
    public static func clampedSlots(_ raw: Int?, keyCount: Int) -> Int {
        let wanted = max(raw ?? defaultSlots, keyCount)
        return slotChoices.first { $0 >= wanted } ?? maxKeys
    }
}
