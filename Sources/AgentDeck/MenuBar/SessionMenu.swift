import AppKit
import SwiftUI

/// The menu bar window: live sessions, the deck URL, and app actions.
struct SessionMenu: View {
    let model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            sessionList
            Divider()
            CastMenu(deckURL: model.deckURL, devices: model.castDevices.devices, cast: model.cast)
            DeckActions(deckURL: model.deckURL, serverError: model.serverError)
        }
        .padding(12)
        .frame(width: 340)
    }

    @ViewBuilder
    private var sessionList: some View {
        let sessions = model.store.orderedSessions
        if sessions.isEmpty {
            Text("No Claude Code sessions yet")
                .foregroundStyle(.secondary)
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(sessions) { session in
                        Button {
                            NSWorkspace.shared.open(session.handoffURL)
                        } label: {
                            SessionRow(session: session)
                                .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .help("Open in Claude")
                    }
                }
            }
            .frame(maxHeight: 420)
        }
    }
}
