// Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
// SPDX-License-Identifier: GPL-2.0-or-later

import AppKit
import MacroSIPCore

/// Fork #8: the macOS service "Call with MacroSIP" (`NSServices` in Info.plist, written by `make-app.sh`).
/// Select a number in any app, right-click › Services › Call with MacroSIP (or a shortcut from System Settings ›
/// Keyboard › Keyboard Shortcuts › Services): the main window comes forward and the call starts from the
/// default outgoing account.
@MainActor
final class CallService: NSObject {
    private let model: AppModel

    init(model: AppModel) {
        self.model = model
        super.init()
    }

    /// Registers the provider and asks macOS to refresh the Services menu.
    static func install(model: AppModel) -> CallService {
        let service = CallService(model: model)
        NSApp.servicesProvider = service
        NSUpdateDynamicServices()
        return service
    }

    /// `NSMessage` = `callNumber` in Info.plist.
    @objc func callNumber(_ pboard: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>) {
        let text = pboard.string(forType: .string) ?? ""
        guard call(text: text) else {
            error.pointee = L.serviceNoNumber as NSString
            return
        }
    }

    /// Calls the number in `text`; false when no number could be read from it.
    @discardableResult
    func call(text: String) -> Bool {
        guard let number = ServiceNumber.normalize(text) else {
            AppLog.app.info("service: no number in the selection")
            model.showMainWindow()
            model.showBanner(L.serviceNoNumber)
            return false
        }
        AppLog.app.info("service: call \(number)")
        model.showMainWindow()
        model.placeCall(to: number)
        return true
    }
}
