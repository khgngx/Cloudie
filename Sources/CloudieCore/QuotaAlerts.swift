import Foundation

/// Something worth a notification.
public struct QuotaAlert: Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        /// Usage reached this threshold.
        case reached(Int)
        /// A window that had reached a threshold started over.
        case reset
    }

    public let provider: ProviderID
    public let group: String
    public let window: String
    public let percent: Int
    public let kind: Kind

    public var title: String {
        let name = group == provider.displayName ? group : "\(provider.displayName) · \(group)"
        switch kind {
        case .reached: return "\(name): \(window.lowercased()) quota at \(percent)%"
        case .reset: return "\(name): \(window.lowercased()) quota reset"
        }
    }

    public var message: String {
        switch kind {
        case .reached(let threshold): return "You have used \(threshold)% or more of this window."
        case .reset: return "You can use it again."
        }
    }
}

/// Decides which alerts a new reading deserves, and remembers what was already announced so
/// each threshold fires once per window, across refreshes and restarts.
public struct QuotaAlertTracker: Codable, Equatable, Sendable {
    public static let thresholds = [80, 95]
    /// A fall below this means the window started over; small dips around 80% do not.
    static let resetBelow = 70

    private struct Mark: Codable, Equatable, Sendable {
        var threshold: Int
        var resetsAt: Date?
    }
    private var marks: [String: Mark] = [:]

    public init() {}

    /// Feed only fresh, real readings: never sample or saved data.
    public mutating func alerts(for snapshot: UsageSnapshot, provider: ProviderID, now: Date) -> [QuotaAlert] {
        var result: [QuotaAlert] = []
        for group in snapshot.groups {
            for window in group.windows {
                let key = "\(provider.rawValue)|\(group.name)|\(window.title)"
                let percent = window.meter.displayPercent
                func alert(_ kind: QuotaAlert.Kind) -> QuotaAlert {
                    QuotaAlert(provider: provider, group: group.name, window: window.title,
                               percent: percent, kind: kind)
                }

                if let mark = marks[key] {
                    let expired = mark.resetsAt.map { $0 <= now } ?? false
                    if expired || percent < Self.resetBelow {
                        marks[key] = nil
                        if percent < Self.thresholds[0] { result.append(alert(.reset)) }
                    }
                }
                let announced = marks[key]?.threshold ?? 0
                // Only the highest newly crossed threshold, so a jump to 96% sends one alert.
                if let crossed = Self.thresholds.last(where: { percent >= $0 && $0 > announced }) {
                    marks[key] = Mark(threshold: crossed, resetsAt: window.meter.resetsAt)
                    result.append(alert(.reached(crossed)))
                }
            }
        }
        return result
    }
}
