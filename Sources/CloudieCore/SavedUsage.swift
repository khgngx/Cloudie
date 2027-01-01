import Foundation

/// The last good reading of one provider, kept across restarts. Usage numbers only.
public struct SavedUsage: Codable, Equatable, Sendable {
    public static let version = 1
    /// Older numbers say nothing about today's quota.
    public static let maxAge: TimeInterval = 7 * 24 * 3600

    public let version: Int
    public let snapshot: UsageSnapshot
    public let updatedAt: Date

    public init(snapshot: UsageSnapshot, updatedAt: Date) {
        version = Self.version
        self.snapshot = snapshot
        self.updatedAt = updatedAt
    }

    /// nil for corrupt, outdated or empty data.
    public static func decode(_ data: Data, now: Date) -> SavedUsage? {
        guard let saved = try? JSONDecoder().decode(SavedUsage.self, from: data),
              saved.version == version, !saved.snapshot.groups.isEmpty,
              now.timeIntervalSince(saved.updatedAt) <= maxAge else { return nil }
        return saved
    }
}
