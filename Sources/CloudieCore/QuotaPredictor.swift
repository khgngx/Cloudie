import Foundation

/// Estimates when a quota window will reach 100% based on the recent rate of use.
public enum QuotaPredictor {
    public struct Prediction: Equatable, Sendable {
        public let fullAt: Date
        public let percentPerHour: Double

        public func label(timeZone: TimeZone = .current) -> String {
            let formatter = DateFormatter()
            formatter.dateFormat = "HH:mm"
            formatter.timeZone = timeZone
            return "at this pace, full at \(formatter.string(from: fullAt))"
        }
    }

    /// Returns a prediction only when there is enough recent data, usage is increasing,
    /// and 100% would be reached before `resetsAt`.
    public static func predict(
        samples: [UsageSample],
        resetsAt: Date?,
        now: Date,
        lookback: TimeInterval = 2 * 3600,
        minimumSpan: TimeInterval = 300,
        minimumSamples: Int = 2
    ) -> Prediction? {
        let cutoff = now.addingTimeInterval(-lookback)
        let recent = samples
            .filter { $0.date >= cutoff && $0.date <= now }
            .sorted { $0.date < $1.date }

        guard recent.count >= minimumSamples else { return nil }

        // If a quota reset happened inside the lookback window, start after the reset.
        var segmentStart = 0
        for index in 1..<recent.count {
            if recent[index].percent < recent[index - 1].percent {
                segmentStart = index
            }
        }
        let active = Array(recent[segmentStart...])
        guard active.count >= minimumSamples, let first = active.first, let last = active.last else {
            return nil
        }

        let elapsed = last.date.timeIntervalSince(first.date)
        let delta = Double(last.percent - first.percent)
        guard elapsed >= minimumSpan, delta > 0, last.percent < 100 else {
            return nil
        }

        let ratePerSecond = delta / elapsed
        let remainingPercent = Double(100 - last.percent)
        let secondsToFull = remainingPercent / ratePerSecond
        let fullAt = last.date.addingTimeInterval(secondsToFull)

        guard fullAt > now else { return nil }
        if let resetsAt, fullAt >= resetsAt {
            return nil
        }

        return Prediction(fullAt: fullAt, percentPerHour: ratePerSecond * 3600)
    }

    /// The forecast for one group's session window: its recorded points plus the reading on screen.
    public static func sessionForecast(history: UsageHistory, provider: ProviderID, group: UsageGroup,
                                       updatedAt: Date, now: Date) -> Prediction? {
        let title = UsageWindowKind.session.title
        guard let window = group.windows.first(where: { $0.title == title }) else { return nil }
        var samples = history.samples(for: provider, since: now.addingTimeInterval(-2 * 3600))
            .filter { $0.group == group.name && $0.window == title && $0.date < updatedAt }
        samples.append(UsageSample(date: updatedAt, provider: provider.rawValue, group: group.name,
                                   window: title, percent: window.meter.displayPercent))
        return predict(samples: samples, resetsAt: window.meter.resetsAt, now: now)
    }
}
