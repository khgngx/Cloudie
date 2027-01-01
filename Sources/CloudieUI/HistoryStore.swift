import Foundation
import CloudieCore

/// Keeps the history in a local JSON file. Nothing leaves the Mac.
@MainActor
public final class HistoryStore: ObservableObject {
    @Published public private(set) var history = UsageHistory()
    private let file: URL

    public nonisolated static var defaultFile: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Cloudie/history.json")
    }

    public init(file: URL = HistoryStore.defaultFile) {
        self.file = file
        guard let data = try? Data(contentsOf: file) else { return }
        do {
            history = try JSONDecoder().decode(UsageHistory.self, from: data)
        } catch {
            // Keep the unreadable file aside instead of overwriting it.
            NSLog("Cloudie: unreadable history: %@", error.localizedDescription)
            try? FileManager.default.moveItem(at: file, to: file.appendingPathExtension("corrupt"))
        }
    }

    public func record(_ snapshot: UsageSnapshot, from provider: ProviderID, at date: Date = Date()) {
        history.record(snapshot, provider: provider, at: date)
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            try JSONEncoder().encode(history).write(to: file, options: .atomic)
        } catch {
            NSLog("Cloudie: could not save history: %@", error.localizedDescription)
        }
    }
}
