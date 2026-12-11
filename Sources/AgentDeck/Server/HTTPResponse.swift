import Foundation

/// A complete HTTP/1.1 response that closes the connection after sending.
struct HTTPResponse: Sendable {
    var status = 200
    var reason = "OK"
    var contentType = "text/plain; charset=utf-8"
    var body = Data()

    static func notFound() -> HTTPResponse {
        HTTPResponse(status: 404, reason: "Not Found", body: Data("Not found".utf8))
    }

    /// The raw bytes to write to the socket.
    var serialized: Data {
        let head = [
            "HTTP/1.1 \(status) \(reason)",
            "Content-Type: \(contentType)",
            "Content-Length: \(body.count)",
            "Cache-Control: no-store",
            "Connection: close",
            "", "",
        ].joined(separator: "\r\n")
        return Data(head.utf8) + body
    }

    /// Headers that open a Server-Sent Events stream.
    static let eventStreamHead = Data([
        "HTTP/1.1 200 OK",
        "Content-Type: text/event-stream",
        "Cache-Control: no-store",
        "Connection: keep-alive",
        "", "",
    ].joined(separator: "\r\n").utf8)
}
