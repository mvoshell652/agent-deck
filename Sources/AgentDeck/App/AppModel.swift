import Foundation
import Observation

/// Wires the event log, session files, store, and deck server together and drives the refresh loop.
@MainActor
@Observable
final class AppModel {
    static let port: UInt16 = 7878
    static let eventLog = URL.homeDirectory.appending(path: ".agentdeck/events.jsonl")

    let store = SessionStore()
    let castDevices = CastDeviceBrowser()
    let cast = CastController()
    private(set) var deckURL: URL?
    private(set) var serverError: String?

    @ObservationIgnored private let tailer = EventTailer(fileURL: AppModel.eventLog)
    @ObservationIgnored private let qrRenderer = QRCodeRenderer()
    @ObservationIgnored private let encoder = JSONEncoder()
    @ObservationIgnored private var server: DeckServer?
    @ObservationIgnored private var lastSnapshot = Data()
    @ObservationIgnored private var refreshLoop: Task<Void, Never>?

    func start() {
        guard refreshLoop == nil else { return }
        let server = DeckServer { [weak self] request in
            guard let self else { return .notFound() }
            return self.route(request)
        }
        server.onProblem = { [weak self] problem in self?.serverError = problem }
        do {
            try server.start(port: Self.port)
            deckURL = server.url
        } catch {
            serverError = error.localizedDescription
        }
        self.server = server
        castDevices.start()

        refreshLoop = Task { [weak self] in
            var tick = 0
            while !Task.isCancelled {
                await self?.refresh()
                tick += 1
                if tick.isMultiple(of: 15) { self?.server?.sendKeepAlive() }
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    /// Pulls new hook events and session files, refreshes session streams, and pushes changes to the deck.
    private func refresh() async {
        let events = await tailer.readNewEvents()
        let files = await SessionFileScanner.scan()
        store.apply(events)
        store.merge(files, now: .now)

        for request in store.takeTimelineRequests() {
            if let items = await TranscriptReader.recentTimeline(at: request.path) {
                store.setTimeline(items, for: request.id)
            }
        }
        store.refreshTimers(now: .now)
        if let deckURL { cast.resumeIfNeeded(url: deckURL, devices: castDevices.devices) }

        let snapshot = sessionsJSON()
        if snapshot != lastSnapshot {
            lastSnapshot = snapshot
            server?.broadcast(snapshot)
        }
    }

    private func sessionsJSON() -> Data {
        (try? encoder.encode(store.deckSessions.map(DeckSession.init))) ?? Data("[]".utf8)
    }

    // MARK: - Routes

    private func route(_ request: HTTPRequest) -> HTTPResponse? {
        guard request.method == "GET" else { return .notFound() }
        switch request.path {
        case "/":
            return HTTPResponse(contentType: "text/html; charset=utf-8", body: DeckPage.html)
        case "/api/sessions":
            return HTTPResponse(contentType: "application/json", body: lastSnapshot.isEmpty ? sessionsJSON() : lastSnapshot)
        case "/events":
            return nil
        case let path where path.hasPrefix("/qr/"):
            let id = String(path.dropFirst(4).replacing(".png", with: ""))
            let target = store.sessions[id]?.handoffURL ?? HandoffLink.codeTab
            guard let png = qrRenderer.png(for: target.absoluteString) else { return .notFound() }
            return HTTPResponse(contentType: "image/png", body: png)
        default:
            return .notFound()
        }
    }
}
