import Foundation
import Network
import Observation

/// Finds Chromecasts and Google TVs with Bonjour (`_googlecast._tcp`).
@MainActor
@Observable
final class CastDeviceBrowser {
    private(set) var devices: [CastDevice] = []
    @ObservationIgnored private var browser: NWBrowser?

    func start() {
        guard browser == nil else { return }
        let browser = NWBrowser(for: .bonjourWithTXTRecord(type: "_googlecast._tcp", domain: nil), using: .tcp)
        browser.browseResultsChangedHandler = { [weak self] results, _ in
            let devices = results.compactMap(Self.device(from:)).sorted { $0.name < $1.name }
            MainActor.assumeIsolated { self?.devices = devices }
        }
        browser.start(queue: .main)
        self.browser = browser
    }

    /// Uses the TXT record's `fn` (friendly name), falling back to the service name.
    private nonisolated static func device(from result: NWBrowser.Result) -> CastDevice? {
        guard case let .service(name, _, _, _) = result.endpoint else { return nil }
        var friendlyName = name
        if case let .bonjour(txt) = result.metadata, let fn = txt["fn"], !fn.isEmpty {
            friendlyName = fn
        }
        return CastDevice(id: name, name: friendlyName, endpoint: result.endpoint)
    }
}
