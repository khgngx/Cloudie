import Foundation

/// What a widget shows for one provider. Written by the app, read by the widget extension.
public struct WidgetProviderSnapshot: Codable, Equatable, Sendable {
    /// Past this age the app is not refreshing (its longest interval is 30 minutes).
    public static let maxAge: TimeInterval = 3600

    public let provider: ProviderID
    public let percentUsed: Int
    public let windowTitle: String
    public let level: UsageLevel
    public let resetsAt: Date?
    public let updatedAt: Date
    /// The latest refresh failed.
    public let isStale: Bool

    public init(provider: ProviderID, percentUsed: Int, windowTitle: String, level: UsageLevel,
                resetsAt: Date?, updatedAt: Date, isStale: Bool) {
        self.provider = provider
        self.percentUsed = min(max(percentUsed, 0), 100)
        self.windowTitle = windowTitle
        self.level = level
        self.resetsAt = resetsAt
        self.updatedAt = updatedAt
        self.isStale = isStale
    }

    /// The same number the menu bar would show for this provider; nil before the first reading.
    public init?(provider: ProviderID, state: UsageState, metric: MenuBarMetric, thresholds: LevelThresholds) {
        guard let snapshot = state.snapshot, let updatedAt = state.updatedAt,
              let headline = snapshot.headline(for: metric, thresholds: thresholds) else { return nil }
        let window = snapshot.groups.first?.windows.first { $0.title == headline.window }
        self.init(provider: provider, percentUsed: headline.percent, windowTitle: headline.window,
                  level: headline.level, resetsAt: window?.meter.resetsAt, updatedAt: updatedAt,
                  isStale: state.isStale)
    }

    /// Also true when the app has not refreshed for a while, or the window has reset since.
    public func isStale(at now: Date) -> Bool {
        isStale || now.timeIntervalSince(updatedAt) >= Self.maxAge || (resetsAt.map { $0 <= now } ?? false)
    }
}

public enum WidgetSnapshotStore {
    /// Relative to the real home folder. Keep in step with Resources/CloudieWidget.entitlements,
    /// which lets the sandboxed widget read this folder.
    static let relativePath = "Library/Application Support/Cloudie/widget-snapshot.json"

    /// The real home folder, also from inside the widget's sandbox, where the usual APIs return
    /// the container.
    public static var defaultURL: URL {
        let home = getpwuid(getuid()).flatMap { $0.pointee.pw_dir }.map { String(cString: $0) } ?? NSHomeDirectory()
        return URL(fileURLWithPath: home).appendingPathComponent(relativePath)
    }

    public static func save(_ snapshots: [WidgetProviderSnapshot], to url: URL = defaultURL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(snapshots).write(to: url, options: .atomic)
    }

    public static func load(from url: URL = defaultURL) -> [WidgetProviderSnapshot] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([WidgetProviderSnapshot].self, from: data)) ?? []
    }
}
