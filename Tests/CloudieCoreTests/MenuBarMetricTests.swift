import XCTest
@testable import CloudieCore

final class MenuBarMetricTests: XCTestCase {
    private let snapshot = UsageSnapshot(groups: [UsageGroup(
        name: "Claude", session: UsageMeter(percent: 20, resetsAt: nil),
        weekly: UsageMeter(percent: 91, resetsAt: nil))])

    func testEachChoice() {
        XCTAssertEqual(snapshot.headline(for: .highest)?.percent, 91)
        XCTAssertEqual(snapshot.headline(for: .session)?.percent, 20)
        XCTAssertEqual(snapshot.headline(for: .session)?.level, .normal)
        XCTAssertEqual(snapshot.headline(for: .weekly)?.percent, 91)
    }

    func testMissingWindowFallsBackToHighest() {
        let only = UsageSnapshot(groups: [UsageGroup(name: "X", windows: [
            UsageWindow(.weekly, meter: UsageMeter(percent: 5, resetsAt: nil))])])
        XCTAssertEqual(only.headline(for: .session)?.window, "Weekly")
        XCTAssertNil(UsageSnapshot(groups: []).headline(for: .session))
    }
}
