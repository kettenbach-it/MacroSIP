// Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
// SPDX-License-Identifier: GPL-2.0-or-later

import Testing
import Foundation
@testable import MacroSIPCore

/// Fork #23: what a left click on the menu bar icon does.
@Suite("Menu bar click")
struct MenuBarClickTests {
    private func decode(_ json: String) throws -> GeneralSettings {
        try JSONDecoder().decode(AppSettings.self, from: Data(json.utf8)).general
    }

    @Test func missingFieldIsMenu() throws {
        #expect(try decode(#"{"general":{}}"#).menuBarClick == .menu)
        #expect(try decode(#"{"callLogLimit":50}"#).menuBarClick == .menu)
        #expect(GeneralSettings().menuBarClick == .menu)
    }

    @Test func windowDecodes() throws {
        #expect(try decode(#"{"general":{"menuBarClick":"window"}}"#).menuBarClick == .window)
    }

    @Test func unknownValueIsMenu() throws {
        let g = try decode(#"{"general":{"menuBarClick":"x","showDockIcon":false}}"#)
        #expect(g.menuBarClick == .menu)
        #expect(g.showDockIcon == false)
    }

    @Test func roundTrip() throws {
        var s = AppSettings()
        s.general.menuBarClick = .window
        let back = try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(s))
        #expect(back.general.menuBarClick == .window)
    }
}
