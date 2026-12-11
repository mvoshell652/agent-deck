import Foundation

/// The parts of an HTTP request line the deck server routes on.
struct HTTPRequest: Sendable {
    let method: String
    let path: String
    /// The `Host` header, lowercased, if present.
    let host: String?

    /// Parses the request line; returns nil until a full header block has arrived.
    init?(data: Data) {
        guard let text = String(data: data, encoding: .utf8),
              text.contains("\r\n\r\n"),
              let requestLine = text.split(separator: "\r\n", maxSplits: 1).first else { return nil }
        let parts = requestLine.split(separator: " ")
        guard parts.count >= 2 else { return nil }
        method = String(parts[0])
        let target = String(parts[1])
        path = target.split(separator: "?", maxSplits: 1).first.map(String.init) ?? target
        host = text.split(separator: "\r\n")
            .first { $0.lowercased().hasPrefix("host:") }
            .map { $0.dropFirst(5).trimmingCharacters(in: .whitespaces).lowercased() }
    }
}
