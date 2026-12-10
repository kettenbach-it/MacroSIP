// Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
// SPDX-License-Identifier: GPL-2.0-or-later

import Foundation
import MacroSIPCore

// Forward a ringing call without answering it (fork #1, SCREENS.md 6.7). Kept in its own file so the
// shared files carry only the hooks: the Forward menu in `IncomingCallContent`, the popover mode in
// `TransferPopover`, `forwardedNote(for:)` in `handleEnded`, and `forwardPrompt` / `forwarding` in `AppModel`.
extension AppModel {
    /// Forwards the ringing call to `target` (number, SIP name or URI, resolved like a dialled number)
    /// without answering it: SIP 302. The call log keeps it as an incoming call with a note.
    func forward(_ id: CallID, to target: String) {
        let target = target.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let call = calls.first(where: { $0.id == id }), let acct = account(call.accountID),
              let dial = DialString.parse(target, account: acct) else { return }
        clearAutoAnswer(id)
        if forwardPrompt == id { forwardPrompt = nil }
        forwarding[id] = target
        run {
            do { try await self.engine.forward(id, to: dial) } catch { self.forwarding[id] = nil; throw error }
        }
    }

    /// "Other…" in the Forward menu: asks for the target in the main window (the floating window
    /// cannot take keyboard input).
    func askForwardTarget(_ id: CallID) {
        forwardPrompt = id
        tab = .dialpad
        bringMainWindowForward()
    }

    /// Targets of the latest forwards, newest first, without duplicates (from the call log notes).
    var recentForwardTargets: [String] {
        var seen = Set<String>()
        return callLog.compactMap { CallLogNote.forwardTarget($0.note) }
            .filter { seen.insert($0).inserted }
            .prefix(Self.recentForwardLimit).map { $0 }
    }

    static let recentForwardLimit = 5

    /// One entry of the Forward menu: what is shown and the target that is forwarded to.
    struct ForwardChoice: Hashable {
        var label: String
        var target: String
    }

    /// The Forward menu's sections: the latest targets, the quick keys (BLF) with a number (not the
    /// DTMF ones) and the favourite contacts' default numbers. Empty sections are left out.
    var forwardSections: [(title: String, choices: [ForwardChoice])] {
        func label(_ name: String?, _ target: String) -> String {
            guard let name, !name.isEmpty, name != target else { return target }
            return "\(name) (\(target))"
        }
        let recent = recentForwardTargets.map { ForwardChoice(label: label(contact(forNumber: $0)?.displayName, $0), target: $0) }
        let keys = quickKeyList.filter { $0.type != .dtmf && !$0.number.trimmingCharacters(in: .whitespaces).isEmpty }
            .map { ForwardChoice(label: label($0.name, $0.number), target: $0.number) }
        let favorites = contacts.filter(\.isFavorite)
            .sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
            .compactMap { c in c.defaultNumber.map { ForwardChoice(label: label(c.displayName, $0.value), target: $0.value) } }
        return [(L.forwardSectionRecent, recent), (L.quickKeysTitle, keys), (L.contactsSectionFavorites, favorites)]
            .filter { !$0.1.isEmpty }
    }

    /// The call-log note of a call that ended because the user forwarded it (302 while ringing), or nil.
    /// Such a call is logged as incoming, not missed. Forgets the target either way once the call ended.
    func forwardedNote(for info: CallInfo) -> String? {
        guard let target = forwarding.removeValue(forKey: info.id), info.direction == .incoming, info.startedAt == nil,
              case .disconnected(302, _) = info.state else { return nil }
        return CallLogNote.forwarded(to: target)
    }
}

extension CallLogNote {
    /// Forwarded while ringing (302): "forwarded:<target as typed>".
    static let forwardedPrefix = "forwarded:"
    static func forwarded(to target: String) -> String { forwardedPrefix + target }
    static func forwardTarget(_ note: String?) -> String? {
        guard let note, note.hasPrefix(forwardedPrefix) else { return nil }
        let t = String(note.dropFirst(forwardedPrefix.count))
        return t.isEmpty ? nil : t
    }
}
