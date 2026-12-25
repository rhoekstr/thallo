import Foundation
import ThalloEngine

/// Keeps the history on this device, and nowhere else.
final class Store {
    private let file = URL.applicationSupportDirectory.appending(path: "history.json")
    /// Writes one at a time, in order, away from the screen's thread.
    private let queue = DispatchQueue(label: "history", qos: .utility)

    /// nil the first time. A file that cannot be read is set aside, not overwritten.
    func load() -> History? {
        guard let data = try? Data(contentsOf: file) else { return nil }
        if let history = try? JSONDecoder().decode(History.self, from: data) { return history }
        let aside = file.deletingPathExtension().appendingPathExtension("unreadable.json")
        try? FileManager.default.removeItem(at: aside)
        try? FileManager.default.moveItem(at: file, to: aside)
        return nil
    }

    func save(_ history: History) {
        queue.async { [file] in
            try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? JSONEncoder().encode(history).write(to: file, options: .atomic)
        }
    }
}
