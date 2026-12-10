// Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
// SPDX-License-Identifier: GPL-2.0-or-later

import AppIntents
import Foundation
import MacroSIPCore

// Fork #26: actions for Shortcuts, Spotlight and Siri. `make-app.sh` turns the compiler's constant values into
// `Metadata.appintents` (appintentsmetadataprocessor); without that file macOS does not see the actions.

/// A contact with a number, for "Call <contact>".
struct ContactEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Contact"
    static let defaultQuery = ContactEntityQuery()

    let id: UUID
    let name: String
    let number: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", subtitle: "\(number)")
    }

    @MainActor init(_ contact: Contact, number: String) {
        id = contact.id
        name = contact.displayName
        self.number = number
    }
}

/// Contacts with a number: favourites first, then by name; search by name or number.
struct ContactEntityQuery: EntityStringQuery {
    @MainActor private static func all() -> [ContactEntity] {
        AppModel.shared.contacts
            .compactMap { c in c.defaultNumber.map { (c, $0.value) } }
            .sorted { a, b in
                if a.0.isFavorite != b.0.isFavorite { return a.0.isFavorite }
                return a.0.displayName.localizedStandardCompare(b.0.displayName) == .orderedAscending
            }
            .map { ContactEntity($0.0, number: $0.1) }
    }

    func entities(for identifiers: [UUID]) async throws -> [ContactEntity] {
        await MainActor.run { Self.all().filter { identifiers.contains($0.id) } }
    }

    func entities(matching string: String) async throws -> [ContactEntity] {
        await MainActor.run {
            Self.all().filter { $0.name.localizedStandardContains(string) || $0.number.contains(string) }
        }
    }

    func suggestedEntities() async throws -> [ContactEntity] {
        await MainActor.run { Array(Self.all().prefix(20)) }
    }
}

enum MacroSIPIntentError: Error, CustomLocalizedStringResourceConvertible {
    case noNumber, noContact, nothingToCallBack

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .noNumber: "That is not a phone number."
        case .noContact: "The contact has no number."
        case .nothingToCallBack: "There is no call to return."
        }
    }
}

struct CallContactIntent: AppIntent {
    static let title: LocalizedStringResource = "Call Contact"
    static let description = IntentDescription("Calls a contact with MacroSIP, from the default outgoing account.")
    static let openAppWhenRun = true

    @Parameter(title: "Contact") var contact: ContactEntity

    static var parameterSummary: some ParameterSummary { Summary("Call \(\.$contact)") }

    @MainActor func perform() async throws -> some IntentResult {
        let model = AppModel.shared
        guard let c = model.contacts.first(where: { $0.id == contact.id }), c.defaultNumber != nil else {
            throw MacroSIPIntentError.noContact
        }
        model.showMainWindow()
        model.placeCall(to: c)
        return .result()
    }
}

struct CallNumberIntent: AppIntent {
    static let title: LocalizedStringResource = "Call Number"
    static let description = IntentDescription("Calls a phone number or SIP address with MacroSIP.")
    static let openAppWhenRun = true

    @Parameter(title: "Number") var number: String

    static var parameterSummary: some ParameterSummary { Summary("Call \(\.$number)") }

    @MainActor func perform() async throws -> some IntentResult {
        guard let n = ServiceNumber.normalize(number) else { throw MacroSIPIntentError.noNumber }
        let model = AppModel.shared
        model.showMainWindow()
        model.placeCall(to: n)
        return .result()
    }
}

struct CallBackIntent: AppIntent {
    static let title: LocalizedStringResource = "Call Back Last Caller"
    static let description = IntentDescription("Returns the latest incoming or missed call.")
    static let openAppWhenRun = true

    @MainActor func perform() async throws -> some IntentResult {
        let model = AppModel.shared
        guard let entry = model.callLog.first(where: { $0.direction != .outgoing }) else {
            throw MacroSIPIntentError.nothingToCallBack
        }
        model.showMainWindow()
        model.callBack(entry)
        return .result()
    }
}

struct SetDoNotDisturbIntent: AppIntent {
    static let title: LocalizedStringResource = "Set Do Not Disturb"
    static let description = IntentDescription("Turns MacroSIP's Do Not Disturb on or off.")

    @Parameter(title: "On", default: true) var on: Bool

    static var parameterSummary: some ParameterSummary { Summary("Turn Do Not Disturb \(\.$on)") }

    @MainActor func perform() async throws -> some IntentResult {
        AppModel.shared.setDND(on ? .on : .off)
        return .result()
    }
}

struct ShowCompactWindowIntent: AppIntent {
    static let title: LocalizedStringResource = "Show Compact Window"
    static let description = IntentDescription("Shows MacroSIP as the compact window (or switches back).")
    static let openAppWhenRun = true

    @Parameter(title: "Compact", default: true) var compact: Bool

    @MainActor func perform() async throws -> some IntentResult {
        AppModel.shared.setCompactWindow(compact)
        AppModel.shared.showMainWindow()
        return .result()
    }
}

/// Phrases for Siri and Spotlight; each must name the app.
struct MacroSIPShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: CallContactIntent(),
                    phrases: ["Call \(\.$contact) with \(.applicationName)", "\(.applicationName) call \(\.$contact)"],
                    shortTitle: "Call Contact", systemImageName: "phone")
        AppShortcut(intent: CallBackIntent(),
                    phrases: ["Call back with \(.applicationName)", "Return the last call with \(.applicationName)"],
                    shortTitle: "Call Back", systemImageName: "phone.arrow.up.right")
        AppShortcut(intent: SetDoNotDisturbIntent(),
                    phrases: ["Do Not Disturb in \(.applicationName)", "Turn on Do Not Disturb in \(.applicationName)"],
                    shortTitle: "Do Not Disturb", systemImageName: "moon")
    }
}
