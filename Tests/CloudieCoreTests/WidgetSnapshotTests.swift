import XCTest
@testable import CloudieCore

final class WidgetSnapshotTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_000_000)

    private func state(resetsIn: TimeInterval = 7_200) -> UsageState {
        var state = UsageState()
        state.succeed(UsageSnapshot(groups: [UsageGroup(
            name: "Claude", session: UsageMeter(percent: 20, resetsAt: now.addingTimeInterval(resetsIn)),
            weekly: UsageMeter(percent: 80, resetsAt: nil))]), at: now)
        return state
    }

    private func widget(_ state: UsageState, _ metric: MenuBarMetric = .highest) -> WidgetProviderSnapshot? {
        WidgetProviderSnapshot(provider: .claude, state: state, metric: metric, thresholds: .standard)
    }

    func testShowsTheMenuBarNumber() {
        XCTAssertEqual(widget(state())?.percentUsed, 80)
        XCTAssertEqual(widget(state())?.level, .warning)
        XCTAssertEqual(widget(state(), .session)?.percentUsed, 20)
        XCTAssertNil(widget(UsageState()))
    }

    func testStaleAfterFailureAgeOrReset() throws {
        let fresh = try XCTUnwrap(widget(state(), .session))
        XCTAssertFalse(fresh.isStale(at: now))
        XCTAssertTrue(fresh.isStale(at: now.addingTimeInterval(WidgetProviderSnapshot.maxAge)))
        XCTAssertTrue(try XCTUnwrap(widget(state(resetsIn: 60), .session)).isStale(at: now.addingTimeInterval(61)))
        var failed = state()
        failed.fail("offline")
        XCTAssertTrue(try XCTUnwrap(widget(failed)).isStale(at: now))
    }

    func testSurvivesSavingAndIgnoresJunk() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        XCTAssertEqual(WidgetSnapshotStore.load(from: url), [])
        let saved = [try XCTUnwrap(widget(state()))]
        try WidgetSnapshotStore.save(saved, to: url)
        XCTAssertEqual(WidgetSnapshotStore.load(from: url), saved)
        try Data("junk".utf8).write(to: url)
        XCTAssertEqual(WidgetSnapshotStore.load(from: url), [])
    }
}
