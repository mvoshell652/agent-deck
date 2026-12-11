import Foundation

/// One Cast v2 channel message: the `CastMessage` protobuf, sent with a 4-byte big-endian length prefix.
/// Only string payloads are used, so the few protobuf fields are encoded by hand.
struct CastMessage: Sendable, Equatable {
    var source = "sender-0"
    var destination = "receiver-0"
    var namespace: String
    var payload: String

    /// The framed bytes to write to the socket.
    var framed: Data {
        var body = Data()
        body.appendVarintField(1, value: 0)             // protocol_version = CASTV2_1_0
        body.appendStringField(2, source)
        body.appendStringField(3, destination)
        body.appendStringField(4, namespace)
        body.appendVarintField(5, value: 0)             // payload_type = STRING
        body.appendStringField(6, payload)
        var length = UInt32(body.count).bigEndian
        return Data(bytes: &length, count: 4) + body
    }

    /// Splits complete frames off the front of `buffer` and decodes them.
    static func takeFrames(from buffer: inout Data) -> [CastMessage] {
        var messages: [CastMessage] = []
        while buffer.count >= 4 {
            let header = buffer.prefix(4)
            let length = header.reduce(0) { $0 << 8 | Int($1) }
            guard buffer.count >= 4 + length else { break }
            let body = Data(buffer.dropFirst(4).prefix(length))
            buffer = Data(buffer.dropFirst(4 + length))
            if let message = CastMessage(protobuf: body) { messages.append(message) }
        }
        return messages
    }

    init(source: String = "sender-0", destination: String = "receiver-0", namespace: String, payload: String) {
        self.source = source
        self.destination = destination
        self.namespace = namespace
        self.payload = payload
    }

    /// Decodes fields 2, 3, 4 and 6 and skips the rest.
    init?(protobuf data: Data) {
        var reader = ProtobufReader(bytes: [UInt8](data))
        var strings: [Int: String] = [:]
        while let key = reader.readVarint() {
            let field = Int(key >> 3)
            switch key & 7 {
            case 0: guard reader.readVarint() != nil else { return nil }
            case 2:
                guard let bytes = reader.readLengthDelimited() else { return nil }
                strings[field] = String(decoding: bytes, as: UTF8.self)
            case 1: guard reader.skip(8) else { return nil }
            case 5: guard reader.skip(4) else { return nil }
            default: return nil
            }
        }
        guard let namespace = strings[4] else { return nil }
        self.init(source: strings[2] ?? "", destination: strings[3] ?? "", namespace: namespace, payload: strings[6] ?? "")
    }
}

private extension Data {
    mutating func appendVarint(_ value: UInt64) {
        var value = value
        repeat {
            var byte = UInt8(value & 0x7F)
            value >>= 7
            if value != 0 { byte |= 0x80 }
            append(byte)
        } while value != 0
    }

    mutating func appendVarintField(_ field: Int, value: UInt64) {
        appendVarint(UInt64(field << 3))
        appendVarint(value)
    }

    mutating func appendStringField(_ field: Int, _ string: String) {
        let bytes = Data(string.utf8)
        appendVarint(UInt64(field << 3 | 2))
        appendVarint(UInt64(bytes.count))
        append(bytes)
    }
}
