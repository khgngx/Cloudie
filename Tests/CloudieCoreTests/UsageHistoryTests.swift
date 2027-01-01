import XCTest
@testable import CloudieCore

final class UsageHistoryTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_000_000)

    private func reading(_ percent: Double) -> UsageSnapshot {
        UsageSnapshot(groups: [UsageGroup(name: "Claude", windows: [
            UsageWindow(.session, meter: UsageMeter(percent: percent, resetsAt: nil))])])
    }

    func testCloseReadingsShareOnePoint() {
        var history = UsageHistory()
        history.record(reading(10), provider: .claude, at: start)
        history.record(reading(20), provider: .claude, at: start.addingTimeInterval(60))
        XCTAssertEqual(history.samples.map(\.percent), [20])
        history.record(reading(30), provider: .claude, at: start.addingTimeInterval(UsageHistory.spacing))
        XCTAssertEqual(history.samples.map(\.percent), [20, 30])
    }

    func testOldPointsAreDropped() {
        var history = UsageHistory()
        history.record(reading(10), provider: .claude, at: start)
        history.record(reading(50), provider: .claude, at: start.addingTimeInterval(UsageHistory.retention + 1))
        XCTAssertEqual(history.samples.map(\.percent), [50])
    }

    func testFiltersByProviderAndDate() {
        var history = UsageHistory()
        history.record(reading(10), provider: .claude, at: start)
        history.record(reading(20), provider: .antigravity, at: start)
        XCTAssertEqual(history.samples(for: .claude, since: start).map(\.percent), [10])
        XCTAssertEqual(history.samples(for: .claude, since: start.addingTimeInterval(1)), [])
    }
}
