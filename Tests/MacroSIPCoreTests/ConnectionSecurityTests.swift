// Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
// SPDX-License-Identifier: GPL-2.0-or-later

import Foundation
import Testing
@testable import MacroSIPCore

@Suite("Connection security")
struct ConnectionSecurityTests {
    @Test func mlkemGroupsArePostQuantum() {
        for group in ["X25519MLKEM768", "SecP256r1MLKEM768", "SecP384r1MLKEM1024", "MLKEM768", "mlkem1024"] {
            #expect(ConnectionSecurity.isPostQuantum(group: group), "\(group)")
            #expect(ConnectionSecurity(transport: .tls, tlsVersion: "TLSv1.3", keyExchange: group).level == .postQuantum)
        }
    }

    @Test func classicalGroupsAreNot() {
        for group in ["x25519", "X25519", "secp256r1", "secp384r1", "X448", "ffdhe2048"] {
            #expect(!ConnectionSecurity.isPostQuantum(group: group), "\(group)")
            #expect(ConnectionSecurity(transport: .tls, tlsVersion: "TLSv1.3", keyExchange: group).level == .classical)
        }
        #expect(ConnectionSecurity(transport: .tls, tlsVersion: "TLSv1.2").level == .classical)
    }

    @Test func udpAndTcpAreUnencrypted() {
        #expect(ConnectionSecurity(transport: .udp).level == .unencrypted)
        #expect(ConnectionSecurity(transport: .tcp).level == .unencrypted)
        // A group on a non-TLS transport cannot happen; it would not make it post-quantum.
        #expect(ConnectionSecurity(transport: .tcp, keyExchange: "X25519MLKEM768").level == .unencrypted)
    }

    @Test func summary() {
        let pq = ConnectionSecurity(transport: .tls, tlsVersion: "TLSv1.3", cipher: "TLS_AES_256_GCM_SHA384",
                                    keyExchange: "X25519MLKEM768")
        #expect(pq.summary == "TLS 1.3 · X25519MLKEM768 · TLS_AES_256_GCM_SHA384")
        #expect(ConnectionSecurity(transport: .tls, tlsVersion: "TLSv1.2", cipher: "ECDHE-ECDSA-AES256-GCM-SHA384").summary
                == "TLS 1.2 · ECDHE-ECDSA-AES256-GCM-SHA384")
        #expect(ConnectionSecurity(transport: .udp).summary == "UDP (unencrypted)")
    }

    @Test func defaultGroupsPutTheHybridsFirst() {
        let names = Engine.defaultTLSGroups.split(separator: ":").map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "?*")) }
        #expect(Array(names.prefix(2)) == ["SecP384r1MLKEM1024", "X25519MLKEM768"])
        #expect(names.contains("X25519") && names.contains("secp384r1"))     // classical fallback
    }
}
