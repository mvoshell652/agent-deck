import AppKit
import SwiftUI

/// The deck URL plus Open, Copy, and Quit.
struct DeckActions: View {
    let deckURL: URL?
    let serverError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let deckURL {
                Text(deckURL.absoluteString)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
            if let serverError {
                Text("TVs and phones can't reach the deck: \(serverError). Check Local Network in Privacy & Security.")
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            HStack {
                Button("Open Deck in Browser") {
                    if let deckURL { NSWorkspace.shared.open(deckURL) }
                }
                .disabled(deckURL == nil)
                Button("Copy Deck URL") {
                    guard let deckURL else { return }
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(deckURL.absoluteString, forType: .string)
                }
                .disabled(deckURL == nil)
                Spacer()
                Button("Quit") { NSApplication.shared.terminate(nil) }
                    .keyboardShortcut("q")
            }
        }
    }
}
