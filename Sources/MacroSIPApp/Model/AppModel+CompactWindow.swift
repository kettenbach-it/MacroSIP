// Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
// SPDX-License-Identifier: GPL-2.0-or-later

import AppKit
import MacroSIPCore

/// Fork #37: the two tabs of the compact window.
enum CompactTab: Hashable { case keys, contacts }

/// Fork #8: the compact window, a narrow mode of the main window (number field, quick keys, favourites).
extension AppModel {
    var compactWindow: Bool { settings.general.compactWindow }

    static let compactWidth: CGFloat = 280
    static let compactMinHeight: CGFloat = 420
    static let compactPreferredHeight: CGFloat = 760

    /// Favourite contacts with a number, sorted by name (the Favorites section).
    var compactFavorites: [Contact] {
        contacts.filter { $0.isFavorite && $0.defaultNumber != nil }
            .sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
    }

    func setCompactWindow(_ on: Bool) {
        guard compactWindow != on else { return }
        updateSettings { $0.general.compactWindow = on }
        if on { DispatchQueue.main.async { [weak self] in self?.fitCompactWindowHeight() } }
    }

    func toggleCompactWindow() { setCompactWindow(!compactWindow) }

    /// Switching to compact: as tall as the screen allows, at most 760 pt; the top edge stays where it is.
    func fitCompactWindowHeight() {
        guard compactWindow, let window = mainWindow, let visible = window.screen?.visibleFrame else { return }
        let height = max(Self.compactMinHeight, min(Self.compactPreferredHeight, visible.height - 60))
        var frame = window.frame
        let content = window.contentRect(forFrameRect: frame)
        let chrome = frame.height - content.height
        let top = frame.maxY
        frame.size.height = height + chrome
        frame.origin.y = max(visible.minY, top - frame.height)
        window.setFrame(frame, display: true, animate: false)
    }
}
