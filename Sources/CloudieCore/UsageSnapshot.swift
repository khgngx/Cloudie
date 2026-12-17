import Foundation

/// Which service a card belongs to.
public enum ProviderID: String, CaseIterable, Identifiable, Sendable {
    case claude, antigravity

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .claude: return "Claude"
        case .antigravity: return "Antigravity"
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
public enum UsageLevel: Equatable, Sendable {
    case normal, warning, critical

    /// Thresholds match the ones the Claude usage endpoint reports (warning 75, critical 90).
    public init(percent: Double) {
        switch percent {
        case ..<75: self = .normal
        case ..<90: self = .warning
        default: self = .critical
        }
    }
}

/// One quota window. `percent` is how much has been USED (0...100), not what is left.
public struct UsageMeter: Equatable, Sendable {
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
    public var level: UsageLevel { UsageLevel(percent: Double(displayPercent)) }
}

/// A pool of quota that is tracked on its own, e.g. "Claude", or Antigravity's "Gemini" and
/// "Claude / GPT". Every group has a short rolling window (session) and a weekly window.
public struct UsageGroup: Equatable, Identifiable, Sendable {
    public var name: String
    public var session: UsageMeter
    public var weekly: UsageMeter

    public var id: String { name }

    public init(name: String, session: UsageMeter, weekly: UsageMeter) {
        self.name = name
        self.session = session
        self.weekly = weekly
    }

    public func meter(_ kind: UsageWindowKind) -> UsageMeter {
        kind == .session ? session : weekly
    }
}

/// The number on the menu bar and which window it came from.
public struct Headline: Equatable, Sendable {
    public let percent: Int
    public let level: UsageLevel
    public let window: UsageWindowKind
}

/// One reading of a provider's usage.
public struct UsageSnapshot: Equatable, Sendable {
    public var groups: [UsageGroup]
    /// nil when the source does not report token counts (the Claude usage endpoint does not).
    public var tokensUsed: Int?

    public init(groups: [UsageGroup], tokensUsed: Int? = nil) {
        self.groups = groups
        self.tokensUsed = tokensUsed
    }

    /// The most constraining window of the first group: you are blocked by whichever of
    /// session/weekly is higher, so a full weekly quota must not show as "3%" on the menu bar.
    /// Ties go to the session window.
    public var headline: Headline? {
        guard let group = groups.first else { return nil }
        let window: UsageWindowKind = group.weekly.displayPercent > group.session.displayPercent ? .weekly : .session
        let meter = group.meter(window)
        return Headline(percent: meter.displayPercent, level: meter.level, window: window)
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

    public var phase: Phase {
        if snapshot != nil { return .loaded }
        return lastError == nil ? .loading : .failed
    }

    /// Data on screen is older than the latest attempt, which failed.
    public var isStale: Bool { snapshot != nil && lastError != nil }

    public mutating func succeed(_ snapshot: UsageSnapshot, at date: Date) {
        self.snapshot = snapshot
        self.lastError = nil
        self.updatedAt = date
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
