import Foundation
import CloudieCore

/// Where one provider's last reading lives.
public struct SnapshotCache {
    private let defaults: UserDefaults
    private let key: String

    public init(provider: ProviderID, defaults: UserDefaults = .standard) {
        self.defaults = defaults
        key = "lastUsage.\(provider.rawValue)"
    }

    public func load(now: Date) -> SavedUsage? {
        defaults.data(forKey: key).flatMap { SavedUsage.decode($0, now: now) }
    }

    public func save(_ usage: SavedUsage) {
        defaults.set(try? JSONEncoder().encode(usage), forKey: key)
    }
}
