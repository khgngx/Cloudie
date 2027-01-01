import XCTest
@testable import CloudieCore

final class QuotaAlertTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_000)

    private func reading(_ session: Double, resetsIn: TimeInterval = 3_600) -> UsageSnapshot {
        let resets = now.addingTimeInterval(resetsIn)
        return UsageSnapshot(groups: [UsageGroup(name: "Claude",
                                                 session: UsageMeter(percent: session, resetsAt: resets),
                                                 weekly: UsageMeter(percent: 1, resetsAt: resets))])
    }

    private func kinds(_ tracker: inout QuotaAlertTracker, _ percent: Double, at date: Date? = nil) -> [QuotaAlert.Kind] {
        tracker.alerts(for: reading(percent), provider: .claude, now: date ?? now).map(\.kind)
    }

    func testEachThresholdFiresOnce() {
        var tracker = QuotaAlertTracker()
        XCTAssertEqual(kinds(&tracker, 79), [])
        XCTAssertEqual(kinds(&tracker, 80), [.reached(80)])
        XCTAssertEqual(kinds(&tracker, 85), [])
        XCTAssertEqual(kinds(&tracker, 95), [.reached(95)])
        XCTAssertEqual(kinds(&tracker, 100), [])
    }

    func testAJumpSendsOnlyTheHighestThreshold() {
        var tracker = QuotaAlertTracker()
        XCTAssertEqual(kinds(&tracker, 97), [.reached(95)])
        XCTAssertEqual(kinds(&tracker, 98), [])
    }

    func testResetIsAnnouncedOnlyAfterAThreshold() {
        var tracker = QuotaAlertTracker()
        XCTAssertEqual(kinds(&tracker, 50), [])
        XCTAssertEqual(kinds(&tracker, 0), [])
        XCTAssertEqual(kinds(&tracker, 82), [.reached(80)])
        XCTAssertEqual(kinds(&tracker, 3), [.reset])
        XCTAssertEqual(kinds(&tracker, 81), [.reached(80)])
    }

    func testSmallDipIsNotAReset() {
        var tracker = QuotaAlertTracker()
        _ = kinds(&tracker, 81)
        XCTAssertEqual(kinds(&tracker, 78), [])
        XCTAssertEqual(kinds(&tracker, 81), [])
    }

    func testPassingTheResetTimeStartsOver() {
        var tracker = QuotaAlertTracker()
        _ = kinds(&tracker, 96)
        let later = now.addingTimeInterval(7_200)
        XCTAssertEqual(kinds(&tracker, 85, at: later), [.reached(80)])
    }

    func testStateSurvivesEncoding() throws {
        var tracker = QuotaAlertTracker()
        _ = kinds(&tracker, 90)
        var restored = try JSONDecoder().decode(QuotaAlertTracker.self, from: JSONEncoder().encode(tracker))
        XCTAssertEqual(kinds(&restored, 91), [])
    }

    func testTitleNamesTheFamilyForAntigravity() {
        let alert = QuotaAlert(provider: .antigravity, group: "Gemini", window: "Weekly", percent: 81, kind: .reached(80))
        XCTAssertEqual(alert.title, "Antigravity · Gemini: weekly quota at 81%")
    }
}
