// Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
// SPDX-License-Identifier: GPL-2.0-or-later

import SwiftUI
import MacroSIPCore

/// Fork #29: the orbit glyph of `SecurityGlyph` (post-quantum style) in SwiftUI. When `animated`, the orbits turn
/// slowly around the nucleus (6 s per turn) and an electron circles the first orbit (2 s per turn); with Reduce
/// Motion it stays still.
struct OrbitGlyphView: View {
    var size: CGFloat = 12
    var animated = false
    var color: Color = .accentColor
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if animated && !reduceMotion {
            TimelineView(.animation) { ctx in
                let t = ctx.date.timeIntervalSinceReferenceDate
                canvas(phase: (turn: t.truncatingRemainder(dividingBy: 6) / 6, electron: t.truncatingRemainder(dividingBy: 2) / 2))
            }
        } else {
            canvas(phase: nil)
        }
    }

    private func canvas(phase: (turn: Double, electron: Double)?) -> some View {
        Canvas { gc, box in
            let s = box.width / 24
            let center = CGPoint(x: box.width / 2, y: box.height / 2)
            let line = max(1, 1.7 * s)
            let turn = (phase?.turn ?? 0) * 360
            for angle in [0.0, 60.0, -60.0] {
                let orbit = Path(ellipseIn: CGRect(x: -10 * s, y: -3.6 * s, width: 20 * s, height: 7.2 * s))
                    .applying(CGAffineTransform(rotationAngle: (angle + turn) * .pi / 180))
                    .applying(CGAffineTransform(translationX: center.x, y: center.y))
                gc.stroke(orbit, with: .color(color), lineWidth: line)
            }
            let r = 2.5 * s
            gc.fill(Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: 2 * r, height: 2 * r)), with: .color(color))
            if let phase {
                let t = phase.electron * 2 * .pi, rot = turn * .pi / 180
                let e = 3.4 * s
                let local = CGPoint(x: 10 * s * cos(t), y: 3.6 * s * sin(t))
                let p = CGPoint(x: center.x + local.x * cos(rot) - local.y * sin(rot),
                                y: center.y + local.x * sin(rot) + local.y * cos(rot))
                gc.fill(Path(ellipseIn: CGRect(x: p.x - e, y: p.y - e, width: 2 * e, height: 2 * e)), with: .color(color))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Fork #29: above the avatar of a quantum-safe call: "Quantum-safe call with". Tooltip: the connection summary.
struct QuantumSafeHeader: View {
    @Environment(AppModel.self) private var model
    let call: CallInfo

    var body: some View {
        Text(L.callQuantumSafeWith).font(.system(size: 11, weight: .semibold)).foregroundStyle(Color.accentColor)
            .lineLimit(1)
            .help(model.quantumSafeHelp(call))
    }
}

/// Fork #29: under the chips of a quantum-safe call, in place of the SRTP chip: where the protection ends.
struct QuantumSafeScope: View {
    @Environment(AppModel.self) private var model
    let call: CallInfo

    var body: some View {
        Text(L.callQuantumSafeNotE2E).font(.system(size: 10.5)).foregroundStyle(Theme.label2)
            .lineLimit(1)
            .help(model.quantumSafeHelp(call))
    }
}

/// Fork #29: three electron orbits around the caller's avatar while the call is quantum-safe. The orbits turn
/// slowly and an electron runs on each; with Reduce Motion they stand still. Adds vertical room so the rotated
/// orbits do not cover the name below.
struct QuantumHalo: ViewModifier {
    let active: Bool
    let size: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if active {
            content
                .frame(width: size * 1.7, height: size * 1.4)
                .overlay {
                    if reduceMotion {
                        halo(time: nil)
                    } else {
                        TimelineView(.animation) { ctx in halo(time: ctx.date.timeIntervalSinceReferenceDate) }
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel(L.callQuantumSafe)
        } else {
            content
        }
    }

    private func halo(time: TimeInterval?) -> some View {
        Canvas { gc, box in
            let center = CGPoint(x: box.width / 2, y: box.height / 2)
            let a = size * 0.8, b = size * 0.26
            let turn = (time.map { $0.truncatingRemainder(dividingBy: 12) / 12 } ?? 0) * 2 * .pi
            for (i, angle) in [0.0, 60.0, -60.0].enumerated() {
                let rot = angle * .pi / 180 + turn
                let orbit = Path(ellipseIn: CGRect(x: -a, y: -b, width: 2 * a, height: 2 * b))
                    .applying(CGAffineTransform(rotationAngle: rot))
                    .applying(CGAffineTransform(translationX: center.x, y: center.y))
                gc.stroke(orbit, with: .color(.accentColor.opacity(0.55)), lineWidth: 1.2)
                // One electron per orbit, a third of a turn apart, about 2.4 s per lap.
                let t = ((time ?? 0) / 2.4 + Double(i) / 3) * 2 * .pi
                let local = CGPoint(x: a * cos(t), y: b * sin(t))
                let p = CGPoint(x: center.x + local.x * cos(rot) - local.y * sin(rot),
                                y: center.y + local.x * sin(rot) + local.y * cos(rot))
                let r = max(2.2, size * 0.055)
                gc.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r)), with: .color(.accentColor))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
