// Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
// SPDX-License-Identifier: GPL-2.0-or-later

#if DEBUG
import Foundation
import MacroSIPCore

/// Fork #29 / #30: self-test checks for quantum-safe calls and the hold music default.
extension DemoState {
    @MainActor
    static func quantumSafeSelftest(_ model: AppModel, check: (String, Bool, String) -> Void) async {
        func wait(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
        await model.engine.hangupAll()
        await wait(0.5)
        // Office: TLS (the mock negotiates X25519MLKEM768) with mandatory SRTP -> quantum-safe.
        model.placeCall(to: "102", account: officeID)
        await wait(2.5)
        let office = model.liveCalls.first
        check("quantum-safe: an Office call (post-quantum TLS + SRTP) is quantum-safe", office.map(model.isQuantumSafe) == true,
              "\(String(describing: office?.isSecure)) \(String(describing: model.connectionSecurity[officeID]?.level))")
        await model.engine.hangupAll()
        await wait(1.0)
        check("quantum-safe: its call log entry is marked", model.callLog.first?.postQuantum == true,
              "\(String(describing: model.callLog.first))")
        // Home: UDP without SRTP -> not quantum-safe, no mark.
        model.placeCall(to: "103", account: homeID)
        await wait(2.5)
        let home = model.liveCalls.first
        check("quantum-safe: a Home call (UDP) is not", home.map(model.isQuantumSafe) == false, "")
        await model.engine.hangupAll()
        await wait(1.0)
        check("quantum-safe: its call log entry has no mark", model.callLog.first?.postQuantum == nil, "")
        check("hold music: a new installation uses the PBX's music", AppSettings().audio.holdMusic == .off, "")
    }
}
#endif
