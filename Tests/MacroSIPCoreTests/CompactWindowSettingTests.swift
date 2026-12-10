// Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
// SPDX-License-Identifier: GPL-2.0-or-later

import Testing
import Foundation
@testable import MacroSIPCore

/// Fork #8: the compact window setting.
@Suite("Compact window setting")
struct CompactWindowSettingTests {
    @Test func offByDefaultAndForOlderFiles() throws {
        #expect(GeneralSettings().compactWindow == false)
        let old = try JSONDecoder().decode(AppSettings.self, from: Data(#"{"general":{"showDockIcon":false}}"#.utf8))
        #expect(old.general.compactWindow == false && old.general.showDockIcon == false)
        let broken = try JSONDecoder().decode(AppSettings.self, from: Data(#"{"general":{"compactWindow":"yes"}}"#.utf8))
        #expect(broken.general.compactWindow == false)
    }

    @Test func roundTrip() throws {
        var s = AppSettings()
        s.general.compactWindow = true
        let back = try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(s))
        #expect(back.general.compactWindow)
    }
}
