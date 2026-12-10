// Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
// SPDX-License-Identifier: GPL-2.0-or-later

import Foundation

/// How an account's SIP connection is protected: the transport and, for TLS, what the handshake
/// negotiated (OpenSSL names). The SDES keys of SRTP travel inside this connection, so its key
/// exchange decides whether recorded calls could later be decrypted with a quantum computer.
public struct ConnectionSecurity: Sendable, Equatable {
    public enum Level: Sendable, Equatable {
        /// TLS with a key exchange that includes ML-KEM (hybrid or pure).
        case postQuantum
        /// TLS with a classical key exchange only (ECDHE, finite-field DH, RSA).
        case classical
        /// UDP or TCP: signalling and SDES keys in clear text.
        case unencrypted
    }

    public var transport: TransportKind
    /// "TLSv1.3"; nil for UDP/TCP.
    public var tlsVersion: String?
    /// "TLS_AES_256_GCM_SHA384"; nil for UDP/TCP.
    public var cipher: String?
    /// The key exchange group, "X25519MLKEM768"; nil for UDP/TCP or when OpenSSL names none.
    public var keyExchange: String?

    public init(transport: TransportKind, tlsVersion: String? = nil, cipher: String? = nil, keyExchange: String? = nil) {
        self.transport = transport
        self.tlsVersion = tlsVersion
        self.cipher = cipher
        self.keyExchange = keyExchange
    }

    public var level: Level {
        guard transport == .tls else { return .unencrypted }
        return Self.isPostQuantum(group: keyExchange) ? .postQuantum : .classical
    }

    /// One line for tooltips and logs: "TLS 1.3 · X25519MLKEM768 · TLS_AES_256_GCM_SHA384", "UDP (unencrypted)".
    public var summary: String {
        guard transport == .tls else { return "\(transport.rawValue.uppercased()) (unencrypted)" }
        let version = tlsVersion.map { $0.replacingOccurrences(of: "TLSv", with: "TLS ") } ?? "TLS"
        return [version, keyExchange, cipher].compactMap { $0?.isEmpty == false ? $0 : nil }.joined(separator: " · ")
    }

    /// Groups whose key exchange includes ML-KEM (FIPS 203): the hybrids of RFC 10024
    /// (X25519MLKEM768, SecP256r1MLKEM768, SecP384r1MLKEM1024) and pure MLKEM512/768/1024.
    /// A call is quantum-safe (#29) when its account's connection is post-quantum TLS and the call uses SRTP:
    /// the SDES keys travel inside that TLS connection. Per hop (to the PBX), not end to end.
    public static func isQuantumSafeCall(security: ConnectionSecurity?, srtp: Bool) -> Bool {
        srtp && security?.level == .postQuantum
    }

    public static func isPostQuantum(group: String?) -> Bool {
        guard let group else { return false }
        return group.range(of: "MLKEM", options: .caseInsensitive) != nil
    }
}
