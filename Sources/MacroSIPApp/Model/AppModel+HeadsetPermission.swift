// Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
// SPDX-License-Identifier: GPL-2.0-or-later

import AppKit
import MacroSIPCore

/// Fork #27: headsets that macOS counts as keyboard-like are opened only with Input Monitoring. The system
/// prompt comes only from Settings › Audio "Allow…", never by surprise at launch.
extension AppModel {
    /// Whether macOS has already answered "no": then the prompt cannot be shown again and only System Settings helps.
    var headsetInputMonitoringDenied: Bool { IOKitHID().listenAccess() == .denied }

    /// Settings › Audio "Allow…" / "Open System Settings…".
    func allowHeadsetInputMonitoring() {
        if headsetInputMonitoringDenied {
            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") {
                NSWorkspace.shared.open(url)
            }
        } else {
            headsetButtons?.requestAccess()
        }
    }

    /// Opens the waiting headset once Input Monitoring has been switched on (the app became active again).
    func recheckHeadsetInputMonitoring() {
        guard headsetPermissionWaiting != nil else { return }
        headsetButtons?.recheckAccess()
    }
}
