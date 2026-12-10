// Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
// SPDX-License-Identifier: GPL-2.0-or-later

import Foundation
import MacroSIPCore

/// Fork #29: which calls are quantum-safe (post-quantum TLS of the account + SRTP), for the call screen, the
/// incoming call and the call log.
extension AppModel {
    func isQuantumSafe(_ call: CallInfo) -> Bool {
        ConnectionSecurity.isQuantumSafeCall(security: connectionSecurity[call.accountID], srtp: call.isSecure)
    }

    func accountIsPostQuantum(_ id: AccountID) -> Bool {
        connectionSecurity[id]?.level == .postQuantum
    }

    /// Remembers every call that was quantum-safe while live (`afterCallsChanged`), so the call log entry can say so.
    func trackQuantumSafeCalls() {
        for call in calls where call.isLive && isQuantumSafe(call) && !quantumSafeCalls.contains(call.id) {
            quantumSafeCalls.insert(call.id)
        }
    }

    /// The call log mark for a call that ended: true when it was quantum-safe, otherwise nil (no field).
    func takeQuantumSafeMark(_ id: CallID) -> Bool? {
        quantumSafeCalls.remove(id) != nil ? true : nil
    }

    /// Tooltip of the call screen chip: what protects the call and where the protection ends.
    func quantumSafeHelp(_ call: CallInfo) -> String {
        L.callQuantumSafeHelp(connectionSecurity[call.accountID]?.summary ?? "TLS")
    }
}
