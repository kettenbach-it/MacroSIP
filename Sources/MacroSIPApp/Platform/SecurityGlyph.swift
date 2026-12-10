// Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
// SPDX-License-Identifier: GPL-2.0-or-later

import AppKit
import MacroSIPCore
import SwiftUI

/// The orbit glyph that shows how an account's SIP connection is protected: three electron orbits
/// around a nucleus. Post-quantum: solid orbits and a filled nucleus. Classical: the same, outlined,
/// with a slash. Unencrypted: dashed orbits. Drawn in one colour, so it works as a menu bar image.
enum SecurityGlyph {
    static func image(_ level: ConnectionSecurity.Level, size: CGFloat, color: NSColor) -> NSImage {
        let image = NSImage(size: NSSize(width: size, height: size))
        image.lockFocus()               // eager drawing on the main thread (see StatusItemController.render)
        draw(level, in: NSRect(x: 0, y: 0, width: size, height: size), color: color)
        image.unlockFocus()
        return image
    }

    static func draw(_ level: ConnectionSecurity.Level, in rect: NSRect, color: NSColor) {
        let s = rect.width / 24                         // designed on a 24 x 24 grid
        let center = NSPoint(x: rect.midX, y: rect.midY)
        let line = max(1, 1.7 * s)
        let ink = level == .unencrypted ? color.withAlphaComponent(0.55) : color
        ink.setStroke()
        for angle in [0.0, 60.0, -60.0] {
            let orbit = NSBezierPath(ovalIn: NSRect(x: -10 * s, y: -3.6 * s, width: 20 * s, height: 7.2 * s))
            var t = AffineTransform(translationByX: center.x, byY: center.y)
            t.rotate(byDegrees: angle)
            orbit.transform(using: t)
            orbit.lineWidth = line
            if level == .unencrypted { orbit.setLineDash([2 * s, 2 * s], count: 2, phase: 0) }
            orbit.stroke()
        }
        let r = 2.5 * s
        let nucleus = NSBezierPath(ovalIn: NSRect(x: center.x - r, y: center.y - r, width: 2 * r, height: 2 * r))
        if level == .postQuantum {
            ink.setFill(); nucleus.fill()
        } else {
            nucleus.lineWidth = line * 0.8; nucleus.stroke()
        }
        if level == .classical {
            let slash = NSBezierPath()
            slash.move(to: NSPoint(x: rect.minX + 4 * s, y: rect.minY + 4 * s))
            slash.line(to: NSPoint(x: rect.maxX - 4 * s, y: rect.maxY - 4 * s))
            slash.lineWidth = line * 1.2; slash.lineCapStyle = .round
            slash.stroke()
        }
    }

    static func title(_ level: ConnectionSecurity.Level) -> String {
        switch level {
        case .postQuantum: L.securityPostQuantum
        case .classical: L.securityClassical
        case .unencrypted: L.securityUnencrypted
        }
    }

    /// "Post-quantum protected: TLS 1.3 · X25519MLKEM768 · TLS_AES_256_GCM_SHA384"
    static func help(_ security: ConnectionSecurity) -> String {
        "\(title(security.level)): \(security.summary)"
    }
}

/// The glyph next to an account's status dot; nothing while the connection is unknown.
struct SecurityBadge: View {
    var security: ConnectionSecurity?
    var size: CGFloat = 13

    var body: some View {
        if let security {
            let color: NSColor = switch security.level {
            case .postQuantum: .controlAccentColor
            case .classical: .systemOrange
            case .unencrypted: .secondaryLabelColor
            }
            Image(nsImage: SecurityGlyph.image(security.level, size: size * 2, color: color))
                .resizable()
                .frame(width: size, height: size)
                .help(SecurityGlyph.help(security))
                .accessibilityLabel(SecurityGlyph.help(security))
        }
    }
}
