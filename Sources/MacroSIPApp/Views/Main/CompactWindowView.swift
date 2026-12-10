// Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
// SPDX-License-Identifier: GPL-2.0-or-later

import SwiftUI
import MacroSIPCore

/// Fork #8: the main window as a narrow strip: account and number field, the ringing call or a call bar, quick keys
/// (two columns, BLF lamps) and favourite contacts with their presence; no dial pad and no tabs.
struct CompactWindowView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                AccountRow()
                NumberRow()
            }
            .zIndex(2)
            if let incoming = model.incomingCall {
                Divider()
                IncomingCallContent(call: incoming, inPanel: true)
            } else if let call = model.currentCall ?? model.liveCalls.first {
                Divider()
                CompactCallBar(call: call)
            }
            // Fork #37: keys and favourites on the first tab, the contacts on the second.
            SegmentedTabs(items: [.init(value: CompactTab.keys, title: L.compactTabKeys),
                                  .init(value: CompactTab.contacts, title: L.tabsContacts)],
                          selection: $model.compactTab)
                .padding(.horizontal, 10)
                .padding(.bottom, 8)
            Divider()
            Group {
                switch model.compactTab {
                case .keys:
                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) {
                            quickKeys
                            favorites
                            if model.quickKeyList.isEmpty && model.compactFavorites.isEmpty {
                                Text(L.compactEmpty).font(.system(size: 11.5)).foregroundStyle(Theme.label2)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(10)
                    }
                case .contacts:
                    ContactsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.content)
            .zIndex(0)
            Divider()
            StatusBar()
        }
        .frame(width: AppModel.compactWidth)
        .frame(minHeight: AppModel.compactMinHeight, maxHeight: .infinity)
        .overlay(alignment: .bottom) { BannerView().padding(.bottom, 32) }
    }

    @ViewBuilder private var quickKeys: some View {
        let keys = model.quickKeyList
        if !keys.isEmpty {
            section(L.quickKeysTitle)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 4), GridItem(.flexible(), spacing: 4)], spacing: 4) {
                ForEach(Array(keys.enumerated()), id: \.element.id) { index, key in
                    QuickKeyButton(key: key, index: index, compact: true)
                }
            }
        }
    }

    @ViewBuilder private var favorites: some View {
        let favs = model.compactFavorites
        if !favs.isEmpty {
            section(L.compactFavorites)
            VStack(spacing: 2) {
                ForEach(favs) { CompactFavoriteRow(contact: $0) }
            }
        }
    }

    private func section(_ title: String) -> some View {
        Text(title).font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.label2)
    }
}

/// A favourite contact: presence dot, name, number; a click calls the default number.
private struct CompactFavoriteRow: View {
    @Environment(AppModel.self) private var model
    let contact: Contact
    @Local private var hovering = false

    var body: some View {
        Button { model.placeCall(to: contact) } label: {
            HStack(spacing: 7) {
                if contact.subscribePresence {
                    PresenceDot(status: model.presenceStatus(for: contact), ring: Theme.content)
                } else {
                    Color.clear.frame(width: 8, height: 8)
                }
                Text(contact.displayName).font(.system(size: 12.5, weight: .medium)).lineLimit(1)
                Spacer(minLength: 4)
                Text(contact.defaultNumber?.value ?? "").font(.system(size: 11)).foregroundStyle(Theme.label2).lineLimit(1)
            }
            .padding(.horizontal, 8)
            .frame(height: 28)
            .background(RoundedRectangle(cornerRadius: 7).fill(hovering ? Theme.fill2 : Theme.fill))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(model.effectiveAccount == nil)
        .onHover { hovering = $0 }
        .help(L.compactCallHelp(contact.displayName))
    }
}

/// While a call is live: avatar (with the electrons when quantum-safe), name, duration, then Mute, Hold and End.
private struct CompactCallBar: View {
    @Environment(AppModel.self) private var model
    let call: CallInfo

    var body: some View {
        let name = model.name(for: call.remote)
        let quantumSafe = model.isQuantumSafe(call)
        VStack(spacing: 4) {
            // As the full call screen: header, the avatar with the orbiting electrons of a quantum-safe call (#29).
            if quantumSafe {
                Text(L.callQuantumSafeWith).font(.system(size: 10.5, weight: .semibold)).foregroundStyle(Color.accentColor)
                    .lineLimit(1).help(model.quantumSafeHelp(call))
            }
            AvatarView(name: name, size: 34, contact: model.contact(for: call.remote))
                .modifier(QuantumHalo(active: quantumSafe, size: 34))
            Text(name).font(.system(size: 13.5, weight: .semibold)).lineLimit(1)
            HStack(spacing: 4) {
                LiveElapsed(call: call)
                if quantumSafe { Text("· \(L.callQuantumSafeNotE2E)").lineLimit(1) }
            }
            .font(.system(size: 10.5)).foregroundStyle(Theme.label2)
            .help(quantumSafe ? model.quantumSafeHelp(call) : "")
            HStack(spacing: 6) {
                barButton(call.isMuted ? "mic.slash.fill" : "mic.fill", L.callMute, active: call.isMuted) { model.toggleMute(call) }
                barButton("pause.fill", L.callHold, active: call.isOnHold) { model.toggleHold(call) }
                Button { model.hangup(call.id) } label: {
                    Image(systemName: "phone.down.fill").font(.system(size: 12)).foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 26).background(RoundedRectangle(cornerRadius: 7).fill(Theme.red))
                }
                .buttonStyle(.plain)
                .help(L.callEnd)
                .keyboardShortcut("d", modifiers: .command)
            }
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
    }

    private func barButton(_ symbol: String, _ help: String, active: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 12))
                .foregroundStyle(active ? Color.white : Color.primary)
                .frame(maxWidth: .infinity, minHeight: 26)
                .background(RoundedRectangle(cornerRadius: 7).fill(active ? Theme.blue : Theme.fill2))
        }
        .buttonStyle(.plain)
        .help(help)
        .accessibilityLabel(help)
    }
}

/// Status bar button that switches between the full and the compact window (⌥⌘K).
struct CompactWindowButton: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let title = model.compactWindow ? L.compactHide : L.compactShow
        Button { model.toggleCompactWindow() } label: {
            Image(systemName: model.compactWindow ? "arrow.up.left.and.arrow.down.right" : "rectangle.portrait")
                .font(.system(size: 11))
                .foregroundStyle(model.compactWindow ? Theme.blue : Theme.label2)
                .frame(width: 20, height: 20).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("\(title) (⌥⌘K)")
        .accessibilityLabel(title)
    }
}
