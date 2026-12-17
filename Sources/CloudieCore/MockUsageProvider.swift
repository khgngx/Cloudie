import Foundation

private func hours(_ h: Double, _ m: Double = 0) -> Date {
    Date().addingTimeInterval(h * 3600 + m * 60)
}

/// PLACEHOLDER Claude data: fixed fake numbers. Not real usage.
public struct MockUsageProvider: UsageProvider {
    public var sessionPercent: Double
    public var weeklyPercent: Double
    public var isSample: Bool

    /// `isSample: false` is for offline UI renders that should look like the live app.
    public init(sessionPercent: Double = 62, weeklyPercent: Double = 34, isSample: Bool = true) {
        self.sessionPercent = sessionPercent
        self.weeklyPercent = weeklyPercent
        self.isSample = isSample
    }

    public func fetch() async throws -> UsageSnapshot {
        UsageSnapshot(groups: [
            UsageGroup(name: "Claude",
                       session: UsageMeter(percent: sessionPercent, resetsAt: hours(2, 14)),
                       weekly: UsageMeter(percent: weeklyPercent, resetsAt: hours(3 * 24 + 4))),
        ])
    }
}

/// PLACEHOLDER Antigravity data: two quota groups, each with a session and a weekly window.
/// All numbers are fake. TODO: replace with a real source once one is chosen.
public struct SampleAntigravityProvider: UsageProvider {
    public var isSample: Bool { true }
    public init() {}

    public func fetch() async throws -> UsageSnapshot {
        UsageSnapshot(groups: [
            UsageGroup(name: "Gemini",
                       session: UsageMeter(percent: 38, resetsAt: hours(3, 41)),
                       weekly: UsageMeter(percent: 22, resetsAt: hours(5 * 24 + 2))),
            UsageGroup(name: "Claude / GPT",
                       session: UsageMeter(percent: 71, resetsAt: hours(1, 12)),
                       weekly: UsageMeter(percent: 54, resetsAt: hours(4 * 24 + 21))),
        ])
    }
}
