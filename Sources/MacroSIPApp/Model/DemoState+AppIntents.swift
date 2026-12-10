// Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
// SPDX-License-Identifier: GPL-2.0-or-later

#if DEBUG
import AppIntents
import Foundation
import MacroSIPCore

/// Fork #26: self-test checks that run the App Intents against the app model (as Shortcuts would).
extension DemoState {
    @MainActor
    static func appIntentsSelftest(_ model: AppModel, check: (String, Bool, String) -> Void) async {
        func wait(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
        guard model === AppModel.shared else {
            check("app intents: the demo runs on the shared model", false, "")
            return
        }
        await model.engine.hangupAll()
        await wait(0.5)

        var callNumber = CallNumberIntent()
        callNumber.number = "+49 (0) 30 555-0100"
        _ = try? await callNumber.perform()
        await wait(1.5)
        check("app intents: Call Number normalises and calls", model.liveCalls.contains { $0.remote.number.contains("49305550100") },
              "\(model.liveCalls.map(\.remote.number))")
        await model.engine.hangupAll()
        await wait(0.8)

        var bad = CallNumberIntent()
        bad.number = "hello"
        var refused = false
        do { _ = try await bad.perform() } catch { refused = true }
        check("app intents: Call Number refuses text without a number", refused && model.liveCalls.isEmpty, "")

        let suggested = (try? await ContactEntityQuery().suggestedEntities()) ?? []
        let favouritesFirst = suggested.prefix(while: { e in model.contacts.first { $0.id == e.id }?.isFavorite == true }).count
        check("app intents: contact suggestions list the favourites first",
              !suggested.isEmpty && favouritesFirst == model.contacts.filter { $0.isFavorite && $0.defaultNumber != nil }.count,
              "\(suggested.prefix(4).map(\.name))")
        if let first = suggested.first {
            var callContact = CallContactIntent()
            callContact.contact = first
            _ = try? await callContact.perform()
            await wait(1.5)
            check("app intents: Call Contact calls the contact's number", model.liveCalls.contains { $0.remote.number == first.number },
                  "\(first.number) \(model.liveCalls.map(\.remote.number))")
            await model.engine.hangupAll()
            await wait(0.8)
        }

        var dnd = SetDoNotDisturbIntent()
        dnd.on = true
        _ = try? await dnd.perform()
        let on = model.doNotDisturb
        dnd.on = false
        _ = try? await dnd.perform()
        check("app intents: Set Do Not Disturb switches it on and off", on && !model.doNotDisturb, "")
    }
}
#endif
