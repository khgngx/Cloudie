import XCTest
@testable import CloudieUI
import CloudieCore

/// The mascot's face follows the percent used: on track, high, near limit.
final class MascotMoodTests: XCTestCase {
    private func mood(_ percent: Double) -> MascotMood {
        MascotMood(level: UsageLevel(percent: percent))
    }

    func testOnTrackBelow75() {
        XCTAssertEqual(mood(0), .happy)
        XCTAssertEqual(mood(74.9), .happy)
    }

    func testHighFrom75To89() {
        XCTAssertEqual(mood(75), .neutral)
        XCTAssertEqual(mood(89.9), .neutral)
    }

    func testNearLimitFrom90() {
        XCTAssertEqual(mood(90), .worried)
        XCTAssertEqual(mood(100), .worried)
    }
}
