import Darwin
import Foundation

/// Lists the session metadata files Claude Code writes for running sessions.
enum SessionFileScanner {
    static let directory = URL.homeDirectory.appending(path: ".claude/sessions", directoryHint: .isDirectory)

    /// Reads every `<pid>.json` file and marks whether its process is still alive.
    @concurrent
    static func scan() async -> [SessionFileInfo] {
        let decoder = JSONDecoder()
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        return files
            .filter { $0.pathExtension == "json" }
            .compactMap { url in
                guard let data = try? Data(contentsOf: url),
                      var info = try? decoder.decode(SessionFileInfo.self, from: data) else { return nil }
                info.isAlive = kill(info.pid, 0) == 0 || errno == EPERM
                return info
            }
    }
}
