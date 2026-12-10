// Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
// SPDX-License-Identifier: GPL-2.0-or-later

import SwiftUI
import MacroSIPCore

/// 6.7 Forward (fork #1): the button below the answer buttons of the incoming call (6.1, 6.4, 6.6).
struct ForwardMenu: View {
    @Environment(AppModel.self) private var model
    let call: CallInfo
    let inPanel: Bool

    /// 6.7: sections Recent, Quick keys (BLF) and Favorites, then "Other…" (a popover in the main window;
    /// from the floating window, which takes no keyboard input, it brings the main window forward first).
    var body: some View {
        let sections = model.forwardSections
        return Menu {
            ForEach(sections, id: \.title) { section in
                Section(section.title) {
                    ForEach(section.choices, id: \.self) { choice in
                        Button(choice.label) { model.forward(call.id, to: choice.target) }
                    }
                }
            }
            if !sections.isEmpty { Divider() }
            Button(L.incomingForwardOther) {
                if inPanel { model.askForwardTarget(call.id) } else { model.forwardPrompt = call.id }
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "arrowshape.turn.up.right.fill").font(.system(size: 11))
                Text(L.incomingForward).font(.system(size: 12.5, weight: .medium))
            }
            .frame(maxWidth: .infinity, minHeight: 28)
            .background(RoundedRectangle(cornerRadius: 8).fill(Theme.control))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.controlBorder, lineWidth: 0.5))
            .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .frame(maxWidth: .infinity)
        .help(L.incomingForwardHelp)
        .accessibilityLabel(L.incomingForward)
        .popover(isPresented: Binding(get: { !inPanel && model.forwardPrompt == call.id },
                                      set: { if !$0, model.forwardPrompt == call.id { model.forwardPrompt = nil } }),
                 arrowEdge: .bottom) {
            TransferPopover(call: call, mode: .forward) { model.forwardPrompt = nil }
        }
    }
}
