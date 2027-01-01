import Foundation

/// One point on the history chart.
public struct UsageSample: Codable, Hashable, Sendable {
    public let date: Date
    public let provider: String
    public let group: String
    public let window: String
    public let percent: Int

    /// The line this sample belongs to.
    public var series: String { "\(group) · \(window)" }
}

/// Percent-used samples over time, bounded so the file never grows without limit.
public struct UsageHistory: Codable, Equatable, Sendable {
    public static let retention: TimeInterval = 14 * 24 * 3600
    /// At most one stored point per line in this long.
    public static let spacing: TimeInterval = 5 * 60

    public private(set) var samples: [UsageSample] = []

    public init() {}

    public mutating func record(_ snapshot: UsageSnapshot, provider: ProviderID, at date: Date) {
        samples.removeAll { date.timeIntervalSince($0.date) > Self.retention }
        for group in snapshot.groups {
            for window in group.windows {
                let sample = UsageSample(date: date, provider: provider.rawValue, group: group.name,
                                         window: window.title, percent: window.meter.displayPercent)
                // A changed number within the spacing replaces the point, so peaks are current.
                if let last = samples.lastIndex(where: { $0.provider == sample.provider && $0.series == sample.series }),
                   date.timeIntervalSince(samples[last].date) < Self.spacing {
                    if samples[last].percent != sample.percent {
                        samples[last] = UsageSample(date: samples[last].date, provider: sample.provider,
                                                    group: sample.group, window: sample.window,
                                                    percent: sample.percent)
                    }
                } else {
                    samples.append(sample)
                }
            }
        }
    }

    public func samples(for provider: ProviderID, since: Date) -> [UsageSample] {
        samples.filter { $0.provider == provider.rawValue && $0.date >= since }
    }
}
