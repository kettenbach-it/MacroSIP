// Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
// SPDX-License-Identifier: GPL-2.0-or-later

import SwiftUI
import AppKit

/// Fork #3: keeps the bottom strip fitted to its screen. A screen change re-evaluates the strip height
/// (`AppModel.quickKeyScreenTick`), and after every resize of the main window (the strip appearing or growing) the
/// window is moved up so its bottom stays on the screen.
struct QuickKeyStripTracker: ViewModifier {
    @Environment(AppModel.self) private var model
    let active: Bool

    func body(content: Content) -> some View {
        content
            .onReceive(NotificationCenter.default.publisher(for: NSWindow.didChangeScreenNotification)) { note in
                guard active, (note.object as? NSWindow) === model.mainWindow else { return }
                model.quickKeyScreenTick &+= 1
            }
            .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResizeNotification)) { note in
                guard active, (note.object as? NSWindow) === model.mainWindow else { return }
                model.keepMainWindowOnScreen()
            }
            .onAppear {
                guard active else { return }
                DispatchQueue.main.async { model.keepMainWindowOnScreen() }
            }
    }
}
