// Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
// SPDX-License-Identifier: GPL-2.0-or-later

#if DEBUG
import Foundation

/// Fork #36: the bundle carries the third-party license notices for every linked component.
extension DemoState {
    @MainActor
    static func licensesSelftest(check: (String, Bool, String) -> Void) {
        guard let url = ThirdPartyLicenses.url, let text = try? String(contentsOf: url, encoding: .utf8) else {
            check("third-party licenses: ThirdPartyLicenses.txt is in the app bundle", false, "built without make-app.sh?")
            return
        }
        let needed = ["PJSIP", "OpenSSL", "Apache License", "Opus", "Sparkle", "libsrtp", "WebRTC", "Speex", "GSM 06.10",
                      "libresample", "GNU LESSER GENERAL PUBLIC LICENSE", "iLBC", "GNU GENERAL PUBLIC LICENSE"]
        let missing = needed.filter { !text.contains($0) }
        check("third-party licenses: every linked component and its license text is listed", missing.isEmpty, "\(missing)")
        check("third-party licenses: no G.722.1 (dropped, fork #40)", !text.contains("Polycom"), "")
    }
}
#endif
