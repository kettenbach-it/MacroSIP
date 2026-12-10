// Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
// SPDX-License-Identifier: GPL-2.0-or-later

import Foundation
import Testing
@testable import MacroSIPCore

@Suite("Post-quantum only accounts")
struct PostQuantumOnlyTests {
    static let ids = TransportIDs(udp: 0, tcp: 1, tls: 2, tlsNoVerify: 3, udp6: 4, tcp6: 5, tls6: 6, tls6NoVerify: 7,
                                  tlsStrict: 8, tlsStrictNoVerify: 9, tls6Strict: 10, tls6StrictNoVerify: 11)

    @Test func strictAccountsUseTheStrictTransportOfTheirFamily() {
        var a = AccountConfig(displayName: "PQ", username: "1", domain: "sip.example.com", transport: .tls,
                              postQuantumOnly: true)
        #expect(Self.ids.id(for: a, family: .ipv4) == 8)
        #expect(Self.ids.id(for: a, family: .ipv6) == 10)
        a.verifyTLSCertificate = false
        #expect(Self.ids.id(for: a, family: .ipv4) == 9)
        #expect(Self.ids.id(for: a, family: .ipv6) == 11)
        a.postQuantumOnly = false
        #expect(Self.ids.id(for: a, family: .ipv4) == 3)
    }

    @Test func strictMappingForcesSRTPWithAES256() throws {
        // The account asks for no SRTP: post-quantum only makes it mandatory, with secure signalling.
        let a = AccountConfig(displayName: "PQ", username: "1", domain: "sip.example.com", transport: .tls,
                              srtp: .disabled, postQuantumOnly: true)
        let s = try AccountMapping.settings(for: a, password: "pw", network: .default, transports: Self.ids)
        let back = AccountMapping.withPJConfig(s) { AccountMapping.readBack($0) }
        for (label, x) in [("settings", s), ("pjsua_acc_config", back)] {
            #expect(x.srtp == .mandatory, "\(label)")
            #expect(x.srtpSecureSignaling == 1, "\(label)")
            #expect(x.srtpCryptos == ["AES_256_CM_HMAC_SHA1_80", "AES_256_CM_HMAC_SHA1_32"], "\(label)")
            #expect(x.transportID == 8, "\(label)")
        }
    }

    @Test func normalAccountsKeepAllSuites() throws {
        let a = AccountConfig(displayName: "N", username: "1", domain: "sip.example.com", transport: .tls, srtp: .optional)
        let s = try AccountMapping.settings(for: a, password: "pw", network: .default, transports: Self.ids)
        let back = AccountMapping.withPJConfig(s) { AccountMapping.readBack($0) }
        #expect(s.srtpCryptos.isEmpty && back.srtpCryptos.isEmpty)
        #expect(s.srtp == .optional && s.transportID == 2)
    }

    @Test(arguments: [TransportKind.udp, .tcp])
    func strictNeedsTLS(_ transport: TransportKind) {
        let a = AccountConfig(displayName: "X", username: "1", domain: "sip.example.com", transport: transport,
                              postQuantumOnly: true)
        #expect(throws: EngineError.self) {
            _ = try AccountMapping.settings(for: a, password: "", network: .default, transports: Self.ids)
        }
    }

    @Test func olderFilesDecodeAsOff() throws {
        let json = """
        {"id":{"raw":"6F1C2E4A-0000-4000-8000-000000000001"},"displayName":"Office","username":"1001",
         "domain":"sip.example.com","transport":"tls","srtp":"mandatory","enabled":true,"isDefaultOutgoing":true,
         "registrationInterval":300,"publishPresence":false}
        """
        let a = try JSONDecoder().decode(AccountConfig.self, from: Data(json.utf8))
        #expect(a.postQuantumOnly == false)
        var on = a
        on.postQuantumOnly = true
        let round = try JSONDecoder().decode(AccountConfig.self, from: JSONEncoder().encode(on))
        #expect(round.postQuantumOnly)
    }

    @Test func strictGroupsHaveNoClassicalFallback() {
        let names = Engine.strictTLSGroups.split(separator: ":").map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "?*")) }
        #expect(!names.isEmpty)
        #expect(names.allSatisfy { ConnectionSecurity.isPostQuantum(group: $0) }, "\(names)")
    }
}
