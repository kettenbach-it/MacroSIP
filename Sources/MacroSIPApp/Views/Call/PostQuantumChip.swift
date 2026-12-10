// Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
// SPDX-License-Identifier: GPL-2.0-or-later

import SwiftUI
import MacroSIPCore

/// Fork #29: the orbit glyph of `SecurityGlyph` (post-quantum style) in SwiftUI. When `animated`, an electron
/// circles the first orbit (about 3 s per turn); with Reduce Motion it stays still.
struct OrbitGlyphView: View {
    var size: CGFloat = 12
    var animated = false
    var color: Color = .accentColor
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if animated && !reduceMotion {
            TimelineView(.animation) { ctx in
                canvas(phase: ctx.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3) / 3)
            }
        } else {
            canvas(phase: nil)
        }
    }

    private func canvas(phase: Double?) -> some View {
        Canvas { gc, box in
            let s = box.width / 24
            let center = CGPoint(x: box.width / 2, y: box.height / 2)
            let line = max(1, 1.7 * s)
            for angle in [0.0, 60.0, -60.0] {
                let orbit = Path(ellipseIn: CGRect(x: -10 * s, y: -3.6 * s, width: 20 * s, height: 7.2 * s))
                    .applying(CGAffineTransform(rotationAngle: angle * .pi / 180))
                    .applying(CGAffineTransform(translationX: center.x, y: center.y))
                gc.stroke(orbit, with: .color(color), lineWidth: line)
            }
            let r = 2.5 * s
            gc.fill(Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: 2 * r, height: 2 * r)), with: .color(color))
            if let phase {
                let t = phase * 2 * .pi
                let e = 2.2 * s
                let p = CGPoint(x: center.x + 10 * s * cos(t), y: center.y + 3.6 * s * sin(t))
                gc.fill(Path(ellipseIn: CGRect(x: p.x - e, y: p.y - e, width: 2 * e, height: 2 * e)), with: .color(color))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Fork #29: the call screen chip of a quantum-safe call, in place of "SRTP".
struct QuantumSafeChip: View {
    @Environment(AppModel.self) private var model
    let call: CallInfo

    var body: some View {
        Chip {
            OrbitGlyphView(size: 12, animated: true)
            Text(L.callQuantumSafe).foregroundStyle(Color.accentColor)
        }
        .help(model.quantumSafeHelp(call))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(L.callQuantumSafe)
    }
}
