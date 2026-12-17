import Foundation

public enum Countdown {
    /// Compact remaining-time text: "3d 4h", "2h 14m", "12m", "<1m", "now".
    public static func format(_ interval: TimeInterval) -> String {
        guard interval > 0 else { return "now" }
        let totalMinutes = Int(interval / 60)
        let days = totalMinutes / 1440
        let hours = (totalMinutes % 1440) / 60
        let minutes = totalMinutes % 60

        if days > 0 { return "\(days)d \(hours)h" }
        if hours > 0 { return "\(hours)h \(minutes)m" }
        if minutes > 0 { return "\(minutes)m" }
        return "<1m"
    }
}
