internal import CPJSUA
import Foundation

extension Engine {
    /// Key exchange groups every TLS transport offers, in order (OpenSSL 3.5 group list syntax:
    /// `?` skips a name the library does not know, `*` sends a key share for that group).
    /// SecP384r1MLKEM1024 (P-384 + ML-KEM-1024, CNSA 2.0) first, then X25519MLKEM768 (the common
    /// hybrid, OpenSSL's and the browsers' default); key shares for both, so a server choosing
    /// either needs no extra round trip. Classical groups follow for servers without ML-KEM
    /// (they answer with a HelloRetryRequest).
    public static let defaultTLSGroups =
        "?*SecP384r1MLKEM1024:?*X25519MLKEM768:?X25519:?secp384r1:?secp256r1:?X448:?secp521r1"

    /// How the account's SIP connection is protected right now. nil: engine not started, account
    /// unknown, or a TLS account whose connection is not established yet (no registration yet).
    /// UDP/TCP accounts answer `.unencrypted` at once.
    public func connectionSecurity(of id: AccountID) -> ConnectionSecurity? {
        guard isStarted, let entry = accounts[id] else { return nil }
        let transport = entry.config.transport
        guard transport == .tls else { return ConnectionSecurity(transport: transport) }
        PJ.registerThread()
        var session = cpjsua_tls_session()
        guard cpjsua_acc_tls_session(entry.index, &session) != 0 else { return nil }
        return ConnectionSecurity(transport: .tls,
                                  tlsVersion: Self.text(&session.version),
                                  cipher: Self.text(&session.cipher),
                                  keyExchange: Self.text(&session.group))
    }

    /// A fixed C char array as a String; nil when empty.
    private static func text<T>(_ tuple: inout T) -> String? {
        let s = withUnsafeBytes(of: &tuple) { raw in
            String(decoding: raw.prefix { $0 != 0 }, as: UTF8.self)
        }
        return s.isEmpty ? nil : s
    }
}
