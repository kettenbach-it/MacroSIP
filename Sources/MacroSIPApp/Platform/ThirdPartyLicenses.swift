// Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
// SPDX-License-Identifier: GPL-2.0-or-later

import AppKit

/// Fork #36: the license texts of the third-party software in the app (`Contents/Resources/ThirdPartyLicenses.txt`,
/// written by `scripts/make-licenses.sh`), reachable from the About panel and Help › Third-Party Licenses.
@MainActor
enum ThirdPartyLicenses {
    static var url: URL? { Bundle.main.url(forResource: "ThirdPartyLicenses", withExtension: "txt") }

    /// Opens the notices in the default text viewer; a build without them (swift run) says so in the log.
    static func show() {
        guard let url else {
            AppLog.app.error("third-party licenses: ThirdPartyLicenses.txt is not in the app bundle")
            return
        }
        NSWorkspace.shared.open(url)
    }

    /// A centred line "Third-party licenses" linking to the file, for the About panel's credits.
    static func appendLink(to credits: NSMutableAttributedString) {
        guard let url else { return }
        credits.append(NSAttributedString(string: "\n", attributes: [.font: NSFont.systemFont(ofSize: 11)]))
        credits.append(NSAttributedString(string: L.thirdPartyLicenses,
                                          attributes: [.font: NSFont.systemFont(ofSize: 11), .link: url]))
    }
}
