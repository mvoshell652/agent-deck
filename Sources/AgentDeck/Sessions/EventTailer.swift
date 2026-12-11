import Foundation

/// Reads new lines appended to the hook event log since the previous read.
actor EventTailer {
    private let fileURL: URL
    private var offset: UInt64?
    private var partialLine = Data()
    private let decoder = JSONDecoder()

    /// How much of an existing log to replay on first launch.
    private let bootstrapBytes: UInt64 = 2_000_000

    init(fileURL: URL) {
        self.fileURL = fileURL
    }

    /// Returns the events appended since the last call, oldest first.
    func readNewEvents() -> [HookEvent] {
        guard let handle = try? FileHandle(forReadingFrom: fileURL) else { return [] }
        defer { try? handle.close() }
        guard let end = try? handle.seekToEnd() else { return [] }

        let start: UInt64
        if let offset, offset <= end {
            start = offset
        } else {
            // First read, or the log was truncated: replay only the recent tail.
            start = end > bootstrapBytes ? end - bootstrapBytes : 0
            partialLine.removeAll()
        }
        guard start < end else { return [] }

        try? handle.seek(toOffset: start)
        let chunk = (try? handle.readToEnd()) ?? Data()
        offset = start + UInt64(chunk.count)

        var buffer = partialLine + chunk
        var events: [HookEvent] = []
        while let newline = buffer.firstIndex(of: UInt8(ascii: "\n")) {
            let line = buffer[buffer.startIndex..<newline]
            buffer = Data(buffer[buffer.index(after: newline)...])
            if let event = try? decoder.decode(HookEvent.self, from: line) {
                events.append(event)
            }
        }
        partialLine = buffer
        return events
    }
}
