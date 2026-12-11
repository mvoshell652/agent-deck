import Network

/// A Google Cast receiver found on the local network.
struct CastDevice: Identifiable, Hashable, Sendable {
    /// The Bonjour service name, stable per device.
    let id: String
    /// The name shown in the Google Home app, such as "Living Room TV".
    let name: String
    let endpoint: NWEndpoint
}
