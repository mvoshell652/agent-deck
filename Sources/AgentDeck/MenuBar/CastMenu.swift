import SwiftUI

/// Cast to TV: pick a Chromecast or Google TV, or stop casting.
struct CastMenu: View {
    let deckURL: URL?
    let devices: [CastDevice]
    let cast: CastController

    var body: some View {
        HStack {
            switch cast.state {
            case let .casting(device):
                Label("Casting to \(device)", systemImage: "tv")
                Spacer()
                Button("Stop", action: cast.stop)
            case let .connecting(device):
                ProgressView().controlSize(.small)
                Text("Connecting to \(device)…")
                Spacer()
                Button("Cancel", action: cast.stop)
            case .idle, .failed:
                Menu("Cast to TV", systemImage: "tv") {
                    ForEach(devices) { device in
                        Button(device.name) { startCasting(to: device) }
                    }
                }
                .disabled(devices.isEmpty || deckURL == nil)
                .fixedSize()
                Spacer()
            }
        }
        if case let .failed(message) = cast.state {
            Text(message)
                .font(.caption)
                .foregroundStyle(.red)
        }
    }

    private func startCasting(to device: CastDevice) {
        guard let deckURL else { return }
        cast.cast(deckURL, to: device)
    }
}
