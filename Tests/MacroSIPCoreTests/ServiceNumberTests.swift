// Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
// SPDX-License-Identifier: GPL-2.0-or-later

import Testing
@testable import MacroSIPCore

/// Fork #8: what "Call with MacroSIP" makes of a selected text.
@Suite("Service: number from a selection")
struct ServiceNumberTests {
    @Test(arguments: [
        ("0611 9458649", "06119458649"),
        ("+49 (0) 611 / 94 58-649", "+496119458649"),
        ("+49 (0)611 945864-9", "+496119458649"),
        ("(0611) 945 86 49", "06119458649"),
        ("tel:+49-611-9458649", "+496119458649"),
        ("  Tel.: 0611 9458649\n", "06119458649"),
        ("*8101", "*8101"),
        ("100", "100"),
        ("+1 (555) 010-0199", "+15550100199"),
    ])
    func normalises(_ input: String, _ expected: String) {
        #expect(ServiceNumber.normalize(input) == expected)
    }

    @Test func sipAddressesStay() {
        #expect(ServiceNumber.normalize("sip:jasmin@sip.example.com") == "sip:jasmin@sip.example.com")
        #expect(ServiceNumber.normalize("  sip:100@pbx  ") == "sip:100@pbx")
    }

    @Test func refusesWhatIsNoNumber() {
        #expect(ServiceNumber.normalize("") == nil)
        #expect(ServiceNumber.normalize("hello") == nil)
        #expect(ServiceNumber.normalize("a 7 b") == nil)
        #expect(ServiceNumber.normalize(String(repeating: "1", count: 40)) == nil)
    }

    @Test func onlyTheFirstLineCounts() {
        #expect(ServiceNumber.normalize("0611 9458649\nFax 0611 9458650") == "06119458649")
    }
}
