import Foundation

/// Which service a card belongs to.
public enum ProviderID: String, CaseIterable, Identifiable, Codable, Sendable {
    case claude, antigravity, codex

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .claude: return "Claude"
        case .antigravity: return "Antigravity"
        case .codex: return "Codex"
        }
    }
}

/// The two quota windows every group has.
public enum UsageWindowKind: Equatable, Sendable {
    case session, weekly

    public var title: String { self == .session ? "Session" : "Weekly" }
    /// Spoken for VoiceOver so the window length is never ambiguous.
    public var spoken: String { self == .session ? "5-hour session" : "7-day weekly" }
}

/// Severity band for a percentage. The UI must pair colour with text, not rely on colour alone.
public enum UsageLevel: String, Codable, Equatable, Sendable {
    case normal, warning, critical

    /// Thresholds match the ones the Claude usage endpoint reports (warning 75, critical 90).
    public init(percent: Double, thresholds: LevelThresholds = .standard) {
        switch percent {
        case ..<Double(thresholds.warning): self = .normal
        case ..<Double(thresholds.critical): self = .warning
        default: self = .critical
        }
    }
}

/// One quota window. `percent` is how much has been USED (0...100), not what is left.
public struct UsageMeter: Codable, Equatable, Sendable {
    public var percent: Double
    /// nil when no window is active (nothing to count down to).
    public var resetsAt: Date?

    public init(percent: Double, resetsAt: Date?) {
        self.percent = percent
        self.resetsAt = resetsAt
    }

    /// The whole number shown on screen, clamped to 0...100.
    public var displayPercent: Int { Int(min(max(percent, 0), 100).rounded()) }

    /// Derived from the DISPLAYED number so "90%" is never shown with a "running high" badge.
    public var level: UsageLevel { level(.standard) }

    public func level(_ thresholds: LevelThresholds) -> UsageLevel {
        UsageLevel(percent: Double(displayPercent), thresholds: thresholds)
    }
}

/// One labelled quota, shown as one tile: Claude's "Session" / "Weekly", or one of
/// Antigravity's model families ("Gemini", "Claude/GPT"), which each have a single quota.
public struct UsageWindow: Codable, Equatable, Identifiable, Sendable {
    public var title: String
    /// Spoken for VoiceOver, so the window is never ambiguous.
    public var spoken: String
    public var meter: UsageMeter

    public var id: String { title }

    public init(title: String, spoken: String? = nil, meter: UsageMeter) {
        self.title = title
        self.spoken = spoken ?? title
        self.meter = meter
    }

    public init(_ kind: UsageWindowKind, meter: UsageMeter) {
        self.init(title: kind.title, spoken: kind.spoken, meter: meter)
    }
}

/// A set of quotas reported together, shown side by side as one page.
public struct UsageGroup: Codable, Equatable, Identifiable, Sendable {
    public var name: String
    public var windows: [UsageWindow]

    public var id: String { name }

    public init(name: String, windows: [UsageWindow]) {
        self.name = name
        self.windows = windows
    }

    /// Claude's shape: a 5-hour session window and a 7-day window.
    public init(name: String, session: UsageMeter, weekly: UsageMeter) {
        self.init(name: name, windows: [UsageWindow(.session, meter: session),
                                        UsageWindow(.weekly, meter: weekly)])
    }
}

/// The number on the menu bar and which window it came from.
public struct Headline: Equatable, Sendable {
    public let percent: Int
    public let level: UsageLevel
    public let window: String
}

/// One reading of a provider's usage.
public struct UsageSnapshot: Codable, Equatable, Sendable {
    public var groups: [UsageGroup]
    /// nil when the source does not report token counts (the Claude usage endpoint does not).
    public var tokensUsed: Int?

    public init(groups: [UsageGroup], tokensUsed: Int? = nil) {
        self.groups = groups
        self.tokensUsed = tokensUsed
    }

    /// The most constraining window of the first group: you are blocked by whichever window is
    /// fullest, so a full weekly quota must not show as "3%" on the menu bar.
    /// Ties go to the earlier window (Claude's session).
    public var headline: Headline? {
        guard let windows = groups.first?.windows, var top = windows.first else { return nil }
        for window in windows.dropFirst() where window.meter.displayPercent > top.meter.displayPercent {
            top = window
        }
        return Headline(percent: top.meter.displayPercent, level: top.meter.level, window: top.title)
    }

    /// Every reset time on screen, for scheduling the next refresh.
    public var resetDates: [Date] {
        groups.flatMap(\.windows).compactMap(\.meter.resetsAt)
    }
}

/// What the UI knows about one provider. A failed refresh keeps the last good snapshot
/// (shown as stale) instead of wiping the numbers.
public struct UsageState: Equatable, Sendable {
    public enum Phase: Equatable, Sendable { case loading, loaded, failed }

    public private(set) var snapshot: UsageSnapshot?
    public private(set) var lastError: String?
    public private(set) var updatedAt: Date?

    public init() {}

    /// True while the numbers on screen come from a previous run.
    public private(set) var isRestored = false

    public var phase: Phase {
        if snapshot != nil { return .loaded }
        return lastError == nil ? .loading : .failed
    }

    /// Data on screen is older than the latest attempt, which failed.
    public var isStale: Bool { snapshot != nil && (lastError != nil || isRestored) }

    public mutating func restore(_ snapshot: UsageSnapshot, at date: Date) {
        self.snapshot = snapshot
        self.updatedAt = date
        isRestored = true
    }

    public mutating func succeed(_ snapshot: UsageSnapshot, at date: Date) {
        self.snapshot = snapshot
        self.lastError = nil
        self.updatedAt = date
        isRestored = false
    }

    public mutating func fail(_ message: String) {
        lastError = message
    }
}

/// Seam for a data source; the UI never knows where numbers come from.
public protocol UsageProvider: Sendable {
    /// True for placeholder data, so the UI can label it.
    var isSample: Bool { get }
    func fetch() async throws -> UsageSnapshot
}

public extension UsageProvider {
    var isSample: Bool { false }
}
