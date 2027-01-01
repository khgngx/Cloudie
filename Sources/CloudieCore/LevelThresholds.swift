import Foundation

/// Where the colours and the mascot's mood change.
public struct LevelThresholds: Codable, Equatable, Sendable {
    /// Matches what the Claude usage endpoint reports.
    public static let standard = LevelThresholds(warning: 75, critical: 90)!

    public let warning: Int
    public let critical: Int

    /// nil unless 1 <= warning < critical <= 100.
    public init?(warning: Int, critical: Int) {
        guard warning >= 1, warning < critical, critical <= 100 else { return nil }
        self.warning = warning
        self.critical = critical
    }
}
