import Foundation
import Network

/// A tiny HTTP server for the deck page, its JSON API, QR images, and a Server-Sent Events stream.
@MainActor
final class DeckServer {
    /// Answers one request. `nil` means "open an event stream".
    typealias Router = @MainActor (HTTPRequest) -> HTTPResponse?

    private var listener: NWListener?
    private var streams: [ObjectIdentifier: NWConnection] = [:]
    private var latestEvent: Data?
    private let router: Router
    /// Reports why the listener can't take connections (nil once it can), such as macOS Local Network privacy.
    var onProblem: (@MainActor (String?) -> Void)?
    private(set) var url: URL?
    /// The only `Host` header accepted, which blocks DNS-rebinding pages from reading the API.
    private var allowedHost: String?

    init(router: @escaping Router) {
        self.router = router
    }

    /// Starts listening on the LAN address only. Falls back to localhost when there is no network.
    func start(port: UInt16) throws {
        let host = LANAddress.primaryIPv4() ?? "127.0.0.1"
        guard let nwPort = NWEndpoint.Port(rawValue: port) else { return }
        let parameters = NWParameters.tcp
        parameters.allowLocalEndpointReuse = true
        parameters.requiredLocalEndpoint = .hostPort(host: NWEndpoint.Host(host), port: nwPort)

        let listener = try NWListener(using: parameters)
        listener.newConnectionHandler = { [weak self] connection in
            MainActor.assumeIsolated { self?.accept(connection) }
        }
        listener.stateUpdateHandler = { [weak self] state in
            MainActor.assumeIsolated {
                switch state {
                case .ready: self?.onProblem?(nil)
                case let .waiting(error), let .failed(error): self?.onProblem?(error.localizedDescription)
                default: break
                }
            }
        }
        listener.start(queue: .main)
        self.listener = listener
        url = URL(string: "http://\(host):\(port)/")
        allowedHost = "\(host):\(port)"
    }

    /// Sends a new sessions snapshot to every open event stream.
    func broadcast(_ json: Data) {
        let event = Data("data: ".utf8) + json + Data("\n\n".utf8)
        latestEvent = event
        for connection in streams.values { send(event, on: connection) }
    }

    /// Keeps idle event streams from being closed by proxies or sleeping radios.
    func sendKeepAlive() {
        let comment = Data(": keep-alive\n\n".utf8)
        for connection in streams.values { send(comment, on: connection) }
    }

    // MARK: - Connections

    private func accept(_ connection: NWConnection) {
        connection.stateUpdateHandler = { [weak self] state in
            switch state {
            case .failed, .cancelled:
                MainActor.assumeIsolated { self?.streams[ObjectIdentifier(connection)] = nil }
            default:
                break
            }
        }
        connection.start(queue: .main)
        receive(on: connection, buffer: Data())
    }

    private func receive(on connection: NWConnection, buffer: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 64 * 1024) { [weak self] data, _, isComplete, error in
            MainActor.assumeIsolated {
                guard let self else { return }
                let received = buffer + (data ?? Data())
                if let request = HTTPRequest(data: received) {
                    self.respond(to: request, on: connection)
                } else if error != nil || isComplete || received.count > 64 * 1024 {
                    connection.cancel()
                } else {
                    self.receive(on: connection, buffer: received)
                }
            }
        }
    }

    private func respond(to request: HTTPRequest, on connection: NWConnection) {
        guard request.host == allowedHost else {
            let forbidden = HTTPResponse(status: 403, reason: "Forbidden", body: Data("Forbidden".utf8))
            connection.send(content: forbidden.serialized, completion: .contentProcessed { _ in connection.cancel() })
            return
        }
        guard let response = router(request) else {
            streams[ObjectIdentifier(connection)] = connection
            send(HTTPResponse.eventStreamHead + (latestEvent ?? Data()), on: connection)
            return
        }
        connection.send(content: response.serialized, completion: .contentProcessed { _ in connection.cancel() })
    }

    private func send(_ data: Data, on connection: NWConnection) {
        connection.send(content: data, completion: .contentProcessed { [weak self] error in
            guard error != nil else { return }
            connection.cancel()
            MainActor.assumeIsolated { self?.streams[ObjectIdentifier(connection)] = nil }
        })
    }
}
