import Foundation

/// Compact, Codable snapshot shared between the Cloudie app and a future WidgetKit extension.
public struct WidgetProviderSnapshot: Codable, Equatable, Sendable {
    public let provider: ProviderID
    public let percentUsed: Int
    public let windowTitle: String
    public let resetsAt: Date?
    public let updatedAt: Date
    public let isStale: Bool

    public init(
        provider: ProviderID,
        percentUsed: Int,
        windowTitle: String,
        resetsAt: Date?,
        updatedAt: Date,
        isStale: Bool
    ) {
        self.provider = provider
        self.percentUsed = min(max(percentUsed, 0), 100)
        self.windowTitle = windowTitle
        self.resetsAt = resetsAt
        self.updatedAt = updatedAt
        self.isStale = isStale
    }
}

public enum WidgetSnapshotStore {
    public static func save(_ snapshots: [WidgetProviderSnapshot], to url: URL) throws {
        let dir = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(snapshots)
        try data.write(to: url, options: .atomic)
    }

    public static func load(from url: URL) -> [WidgetProviderSnapshot] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode([WidgetProviderSnapshot].self, from: data)) ?? []
    }
}
