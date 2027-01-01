import Foundation

/// One recorded usage reading for a single provider, group, and window.
public struct UsageSample: Codable, Equatable, Sendable {
    public let provider: ProviderID
    public let group: String
    public let window: String
    public let percent: Double
    public let recordedAt: Date

    public init(provider: ProviderID, group: String, window: String, percent: Double, recordedAt: Date) {
        self.provider = provider
        self.group = group
        self.window = window
        self.percent = min(max(percent, 0), 100)
        self.recordedAt = recordedAt
    }
}

/// Local, bounded history of usage samples. Survives restarts via JSON file storage
/// and never sends data off the machine.
public final class UsageHistoryStore: @unchecked Sendable {
    public let retention: TimeInterval
    public let maxSamples: Int
    public let fileURL: URL?

    private let lock = NSLock()
    private var entries: [UsageSample] = []

    public static var defaultFileURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("Cloudie", isDirectory: true)
            .appendingPathComponent("usage-history.json")
    }

    public init(
        fileURL: URL? = UsageHistoryStore.defaultFileURL,
        retention: TimeInterval = 7 * 24 * 3600,
        maxSamples: Int = 2000
    ) {
        self.fileURL = fileURL
        self.retention = retention
        self.maxSamples = maxSamples
        load()
    }

    public var allSamples: [UsageSample] {
        lock.withLock { entries }
    }

    /// Records every window in `snapshot` at `date`, prunes old/excess entries, and saves.
    public func record(provider: ProviderID, snapshot: UsageSnapshot, at date: Date) {
        var added: [UsageSample] = []
        for group in snapshot.groups {
            for window in group.windows {
                added.append(UsageSample(
                    provider: provider,
                    group: group.name,
                    window: window.title,
                    percent: window.meter.percent,
                    recordedAt: date
                ))
            }
        }
        guard !added.isEmpty else { return }

        let snapshotToSave: [UsageSample] = lock.withLock {
            entries.append(contentsOf: added)
            pruneLocked(now: date)
            return entries
        }
        save(snapshotToSave)
    }

    /// Returns recorded samples for a specific provider, group, and window, sorted oldest first.
    public func samples(for provider: ProviderID, group: String, window: String) -> [UsageSample] {
        lock.withLock {
            entries
                .filter { $0.provider == provider && $0.group == group && $0.window == window }
                .sorted { $0.recordedAt < $1.recordedAt }
        }
    }

    private func pruneLocked(now: Date) {
        let cutoff = now.addingTimeInterval(-retention)
        entries.removeAll { $0.recordedAt < cutoff }
        if entries.count > maxSamples {
            entries.sort { $0.recordedAt < $1.recordedAt }
            entries.removeFirst(entries.count - maxSamples)
        }
    }

    private func load() {
        guard let fileURL, let data = try? Data(contentsOf: fileURL) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let decoded = try? decoder.decode([UsageSample].self, from: data) else { return }
        lock.withLock {
            entries = decoded
        }
    }

    private func save(_ samples: [UsageSample]) {
        guard let fileURL else { return }
        let directory = fileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(samples) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}
