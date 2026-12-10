// Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
// SPDX-License-Identifier: GPL-2.0-or-later

#if DEBUG
import AppKit
import MacroSIPCore

/// Fork #8: demo state `compact` and self-test checks for the compact window and the call service.
extension DemoState {
    /// `compact`: the compact window with 30 quick keys (as `quick-keys-36`) and the demo favourites.
    @MainActor
    static func compactDemo(_ model: AppModel) async {
        await quickKeys36Demo(model, bottom: false)
        model.setCompactWindow(true)
    }

    @MainActor
    static func compactSelftest(_ model: AppModel, check: (String, Bool, String) -> Void) async {
        func wait(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
        func contentSize() -> NSSize { model.mainWindow.map { $0.contentRect(forFrameRect: $0.frame).size } ?? .zero }
        await model.engine.hangupAll()
        await wait(0.5)
        if model.mainWindow != nil {
            model.setQuickKeyPanel(.off)
            model.setCompactWindow(false)
            await wait(0.8)
            let full = contentSize()
            model.setCompactWindow(true)
            await wait(1.0)
            let compact = contentSize()
            check("compact window: 280 pt wide and at least 420 pt tall", compact.width == AppModel.compactWidth && compact.height >= AppModel.compactMinHeight,
                  "\(compact)")
            model.setCompactWindow(false)
            await wait(1.0)
            check("compact window: switching back restores the full window", contentSize().width == full.width, "\(contentSize()) \(full)")
        }
        // Services › Call with MacroSIP
        let service = CallService(model: model)
        let placed = service.call(text: "+49 (0) 611 / 94 58-649")
        await wait(1.5)
        check("call service: a selected number is normalised and called",
              placed && model.liveCalls.contains { $0.remote.number.contains("496119458649") },
              "\(model.liveCalls.map(\.remote.number))")
        await model.engine.hangupAll()
        await wait(0.8)
        let refused = service.call(text: "no number here")
        await wait(0.3)
        check("call service: text without a number is refused with a banner", !refused && model.banner != nil && model.liveCalls.isEmpty,
              "\(String(describing: model.banner))")
    }
}
#endif
