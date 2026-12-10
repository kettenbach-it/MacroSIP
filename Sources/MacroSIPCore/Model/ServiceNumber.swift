// Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
// SPDX-License-Identifier: GPL-2.0-or-later

import Foundation

/// Fork #8: the number to call from a text selected in another app ("Call with MacroSIP" service).
public enum ServiceNumber {
    /// The longest result accepted; longer selections are not a phone number.
    public static let maxLength = 32

    /// "+49 (0) 611 / 94 58-649" -> "+496119458649"; "tel:" is dropped, a "sip:" address is kept as it is.
    /// Only the first non-empty line counts. Keeps digits, `*`, `#` and a leading `+`; "(0)" after a country code
    /// is dropped. nil when fewer than two digits remain or the result is too long.
    public static func normalize(_ text: String) -> String? {
        guard var line = text.split(whereSeparator: \.isNewline).lazy
            .map({ $0.trimmingCharacters(in: .whitespaces) }).first(where: { !$0.isEmpty }) else { return nil }
        if line.lowercased().hasPrefix("sip:") {
            return line.contains(where: \.isWhitespace) ? nil : line
        }
        if line.lowercased().hasPrefix("tel:") { line.removeFirst(4) }
        // "(0)" is the trunk prefix written next to an international number: dropped once a "+" came before it.
        if let plus = line.firstIndex(of: "+"),
           let trunk = line.range(of: #"\(\s*0\s*\)"#, options: .regularExpression), plus < trunk.lowerBound {
            line.removeSubrange(trunk)
        }
        var out = ""
        for ch in line {
            if ch.isASCII, ch.isNumber || ch == "*" || ch == "#" { out.append(ch) }
            else if ch == "+", out.isEmpty { out.append(ch) }
        }
        guard out.filter(\.isNumber).count >= 2, out.count <= maxLength else { return nil }
        return out
    }
}
