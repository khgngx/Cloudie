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

/// PLACEHOLDER Antigravity data in the real provider's shape (5h + weekly per model family).
/// For offline renders only; the app uses AntigravityUsageProvider.
public struct SampleAntigravityProvider: UsageProvider {
    public var isSample: Bool
    public init(isSample: Bool = true) { self.isSample = isSample }

    public func fetch() async throws -> UsageSnapshot {
        UsageSnapshot(groups: [
            UsageGroup(name: "Gemini",
                       session: UsageMeter(percent: 12, resetsAt: hours(3, 41)),
                       weekly: UsageMeter(percent: 38, resetsAt: hours(2 * 24 + 21))),
            UsageGroup(name: "Claude / GPT",
                       session: UsageMeter(percent: 71, resetsAt: hours(1, 12)),
                       weekly: UsageMeter(percent: 46, resetsAt: hours(5 * 24 + 7))),
        ])
    }
}
