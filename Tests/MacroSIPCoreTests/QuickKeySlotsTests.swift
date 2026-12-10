// Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
// SPDX-License-Identifier: GPL-2.0-or-later

import Testing
import Foundation
@testable import MacroSIPCore

/// Fork #3: the number of quick key slots (12, 18, 24, 30, 36).
@Suite("Quick key slots")
struct QuickKeySlotsTests {
    private func decode(_ json: String) throws -> QuickKeysSettings {
        try JSONDecoder().decode(AppSettings.self, from: Data(json.utf8)).quickKeys
    }

    private func keysJSON(_ n: Int) -> String {
        (0..<n).map { #"{"name":"K\#($0)","number":"\#(100 + $0)"}"# }.joined(separator: ",")
    }

    @Test func missingSlotsDecodesAsTwelve() throws {
        #expect(try decode(#"{"quickKeys":{"keys":[]}}"#).slots == 12)
        #expect(try decode(#"{"callLogLimit":50}"#).slots == 12)
        #expect(QuickKeysSettings().slots == 12)
    }

    @Test func slotsRoundTrip() throws {
        var s = AppSettings()
        s.quickKeys.slots = 30
        let back = try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(s))
        #expect(back.quickKeys.slots == 30)
    }

    @Test func slotsNeverBelowStoredKeys() throws {
        #expect(try decode(#"{"quickKeys":{"keys":[\#(keysJSON(20))]}}"#).slots == 24)
        #expect(try decode(#"{"quickKeys":{"slots":12,"keys":[\#(keysJSON(20))]}}"#).slots == 24)
        let s = try decode(#"{"quickKeys":{"slots":12,"keys":[\#(keysJSON(20))]}}"#)
        #expect(s.keys.count == 20)
    }

    @Test func oddAndOutOfRangeValues() {
        #expect(QuickKeysSettings.slotChoices == [12, 18, 24, 30, 36])
        #expect(QuickKeysSettings.clampedSlots(13, keyCount: 0) == 18)
        #expect(QuickKeysSettings.clampedSlots(5, keyCount: 0) == 12)
        #expect(QuickKeysSettings.clampedSlots(99, keyCount: 0) == 36)
        #expect(QuickKeysSettings.clampedSlots(nil, keyCount: 40) == 36)
        #expect(QuickKeysSettings.clampedSlots(30, keyCount: 31) == 36)
    }

    @Test func addRespectsSlots() {
        #expect(QuickKeysSettings.maxKeys == 36)
        var s = QuickKeysSettings()
        s.slots = 18
        for i in 0..<18 {
            let added = s.add(QuickKey(name: "K\(i)", number: "\(i)"))
            #expect(added)
        }
        let overflow = s.add(QuickKey(name: "K18", number: "18"))
        #expect(!overflow)
        #expect(s.keys.count == 18)
    }
}
