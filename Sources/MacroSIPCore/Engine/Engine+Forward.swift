// Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
// SPDX-License-Identifier: GPL-2.0-or-later

internal import CPJSUA
import Foundation

// Forward a ringing call (fork #1); ENGINE.md "Forwarding a ringing call".
extension Engine {
    /// Forwards a ringing incoming call without answering it: SIP 302 Moved Temporarily with the
    /// target as Contact, so the caller's server (Asterisk follows it) calls the target instead.
    /// The call ends with `.disconnected(code: 302, ...)`.
    public func forward(_ id: CallID, to dial: DialString) throws {
        let slot = try liveSlot(id)
        let status = cpjsua_call_redirect(slot, dial.uri, 302)
        if status == PJ_EINVALIDOP { throw EngineError.invalidArgument("call \(id) is not ringing") }
        try PJ.check(status, "forward to \(dial.uri)")
        bridge.emit(.log(level: 3, "engine: call \(slot) forwarded to \(dial.uri) (302)"))
        reconcileTones()
    }
}
