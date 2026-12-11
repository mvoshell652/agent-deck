import Foundation
import Network
import Observation
import Security

/// Casts the deck to a Chromecast or Google TV with a minimal Cast v2 client.
///
/// Flow: TLS to the device on its Bonjour endpoint (port 8009), CONNECT to `receiver-0`, LAUNCH the
/// DashCast receiver, wait for RECEIVER_STATUS to report its `transportId` and its DashCast namespace, CONNECT
/// to it, then send the deck URL with `force: true` so the TV navigates straight to the page. A PING every 5 s
/// keeps it open.
@MainActor
@Observable
final class CastController {
    private(set) var state: CastState = .idle

    /// The community DashCast receiver: loads any URL. Not supported by Google.
    @ObservationIgnored let receiverAppID = "84912283"
    @ObservationIgnored private let connectionNamespace = "urn:x-cast:com.google.cast.tp.connection"
    @ObservationIgnored private let heartbeatNamespace = "urn:x-cast:com.google.cast.tp.heartbeat"
    @ObservationIgnored private let receiverNamespace = "urn:x-cast:com.google.cast.receiver"

    @ObservationIgnored private var connection: NWConnection?
    @ObservationIgnored private var buffer = Data()
    @ObservationIgnored private var requestID = 0
    @ObservationIgnored private var appSessionID: String?
    @ObservationIgnored private var transportID: String?
    @ObservationIgnored private var deckURL: URL?
    @ObservationIgnored private var deviceName = ""
    @ObservationIgnored private var heartbeat: Task<Void, Never>?
    @ObservationIgnored private var launchTimeout: Task<Void, Never>?

    var castingDeviceName: String? {
        if case let .casting(device) = state { return device }
        return nil
    }

    // MARK: - Public

    func cast(_ url: URL, to device: CastDevice) {
        disconnect()
        deckURL = url
        deviceName = device.name
        state = .connecting(device: device.name)

        let connection = NWConnection(to: device.endpoint, using: Self.tlsParameters())
        connection.stateUpdateHandler = { [weak self] newState in
            MainActor.assumeIsolated { self?.connectionChanged(newState) }
        }
        self.connection = connection
        connection.start(queue: .main)

        launchTimeout = Task { [weak self] in
            try? await Task.sleep(for: .seconds(20))
            guard !Task.isCancelled, let self, case .connecting = self.state else { return }
            self.fail("\(device.name) didn't start the receiver")
        }
    }

    func stop() {
        if let appSessionID {
            send(namespace: receiverNamespace, ["type": "STOP", "sessionId": appSessionID, "requestId": nextRequestID()])
        }
        disconnect()
        state = .idle
    }

    // MARK: - Connection

    /// Chromecasts present a self-signed certificate, so the TLS handshake accepts it.
    private nonisolated static func tlsParameters() -> NWParameters {
        let tls = NWProtocolTLS.Options()
        sec_protocol_options_set_verify_block(tls.securityProtocolOptions, { _, _, complete in
            complete(true)
        }, .main)
        return NWParameters(tls: tls, tcp: NWProtocolTCP.Options())
    }

    private func connectionChanged(_ newState: NWConnection.State) {
        switch newState {
        case .ready:
            send(namespace: connectionNamespace, ["type": "CONNECT"])
            send(namespace: receiverNamespace, ["type": "LAUNCH", "appId": receiverAppID, "requestId": nextRequestID()])
            startHeartbeat()
            receive()
        case let .failed(error), let .waiting(error):
            fail("Couldn't reach \(deviceName): \(error.localizedDescription)")
        case .cancelled:
            break
        default:
            break
        }
    }

    private func receive() {
        connection?.receive(minimumIncompleteLength: 1, maximumLength: 64 * 1024) { [weak self] data, _, isComplete, error in
            MainActor.assumeIsolated {
                guard let self else { return }
                if let data { self.buffer.append(data) }
                for message in CastMessage.takeFrames(from: &self.buffer) { self.handle(message) }
                if error != nil || isComplete {
                    if self.castingDeviceName != nil { self.fail("\(self.deviceName) closed the connection") }
                    return
                }
                self.receive()
            }
        }
    }

    private func handle(_ message: CastMessage) {
        guard let object = try? JSONSerialization.jsonObject(with: Data(message.payload.utf8)) as? [String: Any],
              let type = object["type"] as? String else { return }

        switch (message.namespace, type) {
        case (heartbeatNamespace, "PING"):
            send(namespace: heartbeatNamespace, ["type": "PONG"], to: message.source)
        case (receiverNamespace, "RECEIVER_STATUS"):
            receiverStatusChanged(object)
        case (receiverNamespace, "LAUNCH_ERROR"):
            fail("\(deviceName) refused the receiver (\(object["reason"] as? String ?? "unknown reason"))")
        case (connectionNamespace, "CLOSE"):
            if message.source == transportID || message.source == "receiver-0" {
                disconnect()
                state = .idle
            }
        default:
            break
        }
    }

    private func receiverStatusChanged(_ object: [String: Any]) {
        let status = object["status"] as? [String: Any]
        let applications = status?["applications"] as? [[String: Any]] ?? []
        guard let app = applications.first(where: { $0["appId"] as? String == receiverAppID }) else {
            // Something else took over the TV.
            if castingDeviceName != nil {
                disconnect()
                state = .idle
            }
            return
        }
        // DashCast has renamed its namespace before (es.offd → com.madmod), so use whichever one it registers.
        // Until it registers one, its page isn't listening yet and a URL sent now would be lost.
        let namespaces = (app["namespaces"] as? [[String: Any]] ?? []).compactMap { $0["name"] as? String }
        guard transportID == nil, let transport = app["transportId"] as? String, let deckURL,
              let dashCastNamespace = namespaces.first(where: { $0.hasSuffix(".dashcast") }) else { return }
        transportID = transport
        appSessionID = app["sessionId"] as? String
        send(namespace: connectionNamespace, ["type": "CONNECT"], to: transport)
        send(namespace: dashCastNamespace, ["url": deckURL.absoluteString, "force": true, "reload": false, "reload_time": 0], to: transport)
        launchTimeout?.cancel()
        state = .casting(device: deviceName)
    }

    // MARK: - Helpers

    private func send(namespace: String, _ payload: [String: Any], to destination: String = "receiver-0") {
        guard let connection,
              let data = try? JSONSerialization.data(withJSONObject: payload),
              let json = String(data: data, encoding: .utf8) else { return }
        let message = CastMessage(destination: destination, namespace: namespace, payload: json)
        connection.send(content: message.framed, completion: .idempotent)
    }

    private func startHeartbeat() {
        heartbeat?.cancel()
        heartbeat = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(5))
                guard let self, !Task.isCancelled else { return }
                self.send(namespace: self.heartbeatNamespace, ["type": "PING"])
            }
        }
    }

    private func nextRequestID() -> Int {
        requestID += 1
        return requestID
    }

    private func fail(_ message: String) {
        disconnect()
        state = .failed(message)
    }

    private func disconnect() {
        heartbeat?.cancel()
        launchTimeout?.cancel()
        heartbeat = nil
        launchTimeout = nil
        connection?.stateUpdateHandler = nil
        connection?.cancel()
        connection = nil
        buffer.removeAll()
        transportID = nil
        appSessionID = nil
    }
}
