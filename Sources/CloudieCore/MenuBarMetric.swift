import Foundation

/// Which number the menu bar shows.
public enum MenuBarMetric: String, Codable, CaseIterable, Sendable {
    case highest, session, weekly

    public var title: String {
        switch self {
        case .highest: return "Highest"
        case .session: return "Session"
        case .weekly: return "Weekly"
        }
    }
}

public extension UsageSnapshot {
    /// The chosen window of the first group; falls back to the fullest one if it isn't reported.
    func headline(for metric: MenuBarMetric, thresholds: LevelThresholds = .standard) -> Headline? {
        let chosen = metric == .highest ? nil : groups.first?.windows.first { $0.title == metric.title }
        guard let title = chosen?.title ?? headline?.window,
              let window = groups.first?.windows.first(where: { $0.title == title }) else { return nil }
        return Headline(percent: window.meter.displayPercent, level: window.meter.level(thresholds),
                        window: window.title)
    }
}
