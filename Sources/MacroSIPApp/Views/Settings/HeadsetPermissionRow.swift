// Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
// SPDX-License-Identifier: GPL-2.0-or-later

import SwiftUI
import AppKit

/// Fork #27: Settings › Audio, under "Headset buttons": shown while a headset waits for Input Monitoring.
struct HeadsetPermissionRow: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let name = model.headsetPermissionWaiting {
            FormDivider()
            FormRow(label: L.headsetPermissionTitle, help: L.headsetPermissionHelp(name)) {
                Button(model.headsetInputMonitoringDenied ? L.headsetPermissionOpenSettings : L.headsetPermissionAllow) {
                    model.allowHeadsetInputMonitoring()
                }
                .controlSize(.small)
            }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                model.recheckHeadsetInputMonitoring()
            }
        }
    }
}
