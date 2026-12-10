// Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
// SPDX-License-Identifier: GPL-2.0-or-later

import Testing
import Foundation
@testable import MacroSIPCore

/// Fork #29 (quantum-safe calls) and #30 (hold music default).
@Suite("Quantum-safe calls and hold music default")
struct PostQuantumCallTests {
    private let pq = ConnectionSecurity(transport: .tls, tlsVersion: "TLSv1.3", cipher: "TLS_AES_256_GCM_SHA384", keyExchange: "SecP384r1MLKEM1024")
    private let classical = ConnectionSecurity(transport: .tls, tlsVersion: "TLSv1.3", keyExchange: "X25519")

    @Test func quantumSafeNeedsBothMLKEMAndSRTP() {
        #expect(ConnectionSecurity.isQuantumSafeCall(security: pq, srtp: true))
        #expect(!ConnectionSecurity.isQuantumSafeCall(security: pq, srtp: false))
        #expect(!ConnectionSecurity.isQuantumSafeCall(security: classical, srtp: true))
        #expect(!ConnectionSecurity.isQuantumSafeCall(security: ConnectionSecurity(transport: .udp), srtp: true))
        #expect(!ConnectionSecurity.isQuantumSafeCall(security: nil, srtp: true))
    }

    @Test func callLogEntryKeepsTheMarkAndOldFilesHaveNone() throws {
        var e = CallLogEntry(direction: .outgoing, remoteNumber: "100", accountID: AccountID(raw: UUID()))
        e.postQuantum = true
        let back = try JSONDecoder().decode(CallLogEntry.self, from: JSONEncoder().encode(e))
        #expect(back.postQuantum == true)
        var old = try JSONSerialization.jsonObject(with: JSONEncoder().encode(e)) as! [String: Any]
        old.removeValue(forKey: "postQuantum")
        let decoded = try JSONDecoder().decode(CallLogEntry.self, from: JSONSerialization.data(withJSONObject: old))
        #expect(decoded.postQuantum == nil)
    }

    @Test func holdMusicDefaultsToThePBXOnlyForNewInstallations() throws {
        #expect(AppSettings().audio.holdMusic == .off)
        let old = try JSONDecoder().decode(AppSettings.self, from: Data(#"{"audio":{}}"#.utf8))
        #expect(old.audio.holdMusic == .builtIn)
    }
}
