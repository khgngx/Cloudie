import XCTest
@testable import CloudieCore

final class PopoverSwitchingTests: XCTestCase {
    func testSwitchesAwayAndBack() {
        var state = PopoverState()
        XCTAssertEqual(state.selected, .claude)
        state.select(.antigravity)
        XCTAssertEqual(state.selected, .antigravity)
        state.select(.claude)
        XCTAssertEqual(state.selected, .claude)
        state.select(.antigravity)
        state.select(.antigravity)            // selecting the current tab is a no-op
        XCTAssertEqual(state.selected, .antigravity)
    }

    func testTintFollowsHoverThenFallsBackToSelection() {
        var state = PopoverState()
        state.setHover(.antigravity, inside: true)
        XCTAssertEqual(state.tint, .antigravity)
        state.setHover(.antigravity, inside: false)
        XCTAssertEqual(state.tint, .claude)
    }

    func testOutOfOrderHoverEventsKeepTheNewHover() {
        var state = PopoverState()
        state.setHover(.claude, inside: true)
        state.setHover(.antigravity, inside: true)   // enter B arrives before leave A
        state.setHover(.claude, inside: false)
        XCTAssertEqual(state.hovered, .antigravity)
    }

    func testClosingClearsHoverSoTintMatchesSelection() {
        var state = PopoverState(selected: .claude)
        state.setHover(.antigravity, inside: true)
        state.clearHover()
        XCTAssertNil(state.hovered)
        XCTAssertEqual(state.tint, .claude)
    }
}

final class PopoverPagingTests: XCTestCase {
    func testPagesForwardAndBackWithoutWrapping() {
        var state = PopoverState(selected: .antigravity)
        XCTAssertEqual(state.page(for: .antigravity, groupCount: 2), 0)
        XCTAssertFalse(state.canTurn(.previous, groupCount: 2))
        XCTAssertFalse(state.turnPage(.previous, groupCount: 2))

        XCTAssertTrue(state.turnPage(.next, groupCount: 2))
        XCTAssertEqual(state.page(for: .antigravity, groupCount: 2), 1)
        XCTAssertEqual(state.lastDirection, .next)
        XCTAssertFalse(state.turnPage(.next, groupCount: 2))   // already on the last page

        XCTAssertTrue(state.turnPage(.previous, groupCount: 2))
        XCTAssertEqual(state.page(for: .antigravity, groupCount: 2), 0)
        XCTAssertEqual(state.lastDirection, .previous)
    }

    func testEachProviderKeepsItsOwnPage() {
        var state = PopoverState(selected: .antigravity)
        state.turnPage(.next, groupCount: 2)
        state.select(.claude)
        XCTAssertEqual(state.page(for: .claude, groupCount: 1), 0)
        XCTAssertFalse(state.turnPage(.next, groupCount: 1))   // single group: nothing to page
        state.select(.antigravity)
        XCTAssertEqual(state.page(for: .antigravity, groupCount: 2), 1)
    }

    func testPageIsClampedWhenGroupsShrink() {
        let state = PopoverState(selected: .antigravity, pages: [.antigravity: 1])
        XCTAssertEqual(state.page(for: .antigravity, groupCount: 1), 0)
        XCTAssertEqual(state.page(for: .antigravity, groupCount: 0), 0)
        XCTAssertFalse(state.canTurn(.next, groupCount: 0))
    }
}

final class ProviderSwipeTests: XCTestCase {
    func testSwipeMovesBetweenProvidersAndBack() {
        var state = PopoverState()
        XCTAssertTrue(state.swipe(.next, groupCount: 1))
        XCTAssertEqual(state.selected, .antigravity)
        XCTAssertEqual(state.lastDirection, .next)
        XCTAssertTrue(state.swipe(.previous, groupCount: 1))
        XCTAssertEqual(state.selected, .claude)
        XCTAssertEqual(state.lastDirection, .previous)
    }

    func testSwipeStopsAtTheEnds() {
        var state = PopoverState()
        XCTAssertFalse(state.swipe(.previous, groupCount: 1))
        XCTAssertEqual(state.selected, .claude)
        state.select(.antigravity)
        XCTAssertFalse(state.swipe(.next, groupCount: 1))
        XCTAssertEqual(state.selected, .antigravity)
    }

    func testSwipeTurnsGroupPagesBeforeLeavingTheProvider() {
        var state = PopoverState()
        XCTAssertTrue(state.swipe(.next, groupCount: 2))
        XCTAssertEqual(state.selected, .claude)
        XCTAssertEqual(state.page(for: .claude, groupCount: 2), 1)
        XCTAssertTrue(state.swipe(.next, groupCount: 2))      // last page -> next provider
        XCTAssertEqual(state.selected, .antigravity)
    }

    func testSwipeWithNoDataStillSwitchesProvider() {
        var state = PopoverState()
        XCTAssertTrue(state.swipe(.next, groupCount: 0))      // e.g. Antigravity still loading
        XCTAssertEqual(state.selected, .antigravity)
    }

    func testClickingATabSetsSlideDirectionByTabOrder() {
        var state = PopoverState(selected: .antigravity)
        state.select(.claude)
        XCTAssertEqual(state.lastDirection, .previous)
        state.select(.antigravity)
        XCTAssertEqual(state.lastDirection, .next)
        state.select(.antigravity)                            // re-selecting changes nothing
        XCTAssertEqual(state.lastDirection, .next)
    }
}

final class SwipeTrackerTests: XCTestCase {
    func testSmallMovementDoesNothing() {
        var tracker = SwipeTracker(threshold: 30)
        XCTAssertNil(tracker.handle(deltaX: -10, deltaY: 0, phase: .began))
        XCTAssertNil(tracker.handle(deltaX: -15, deltaY: 0, phase: .changed))
        XCTAssertNil(tracker.handle(deltaX: 0, deltaY: 0, phase: .ended))
    }

    func testFiresOncePerGesture() {
        var tracker = SwipeTracker(threshold: 30)
        XCTAssertNil(tracker.handle(deltaX: -20, deltaY: 0, phase: .began))
        XCTAssertEqual(tracker.handle(deltaX: -20, deltaY: 0, phase: .changed), .next)
        XCTAssertNil(tracker.handle(deltaX: -80, deltaY: 0, phase: .changed))   // same gesture
        XCTAssertNil(tracker.handle(deltaX: 0, deltaY: 0, phase: .ended))
        // A new gesture in the other direction fires again.
        XCTAssertNil(tracker.handle(deltaX: 10, deltaY: 0, phase: .began))
        XCTAssertEqual(tracker.handle(deltaX: 25, deltaY: 0, phase: .changed), .previous)
    }

    func testVerticalScrollIsIgnored() {
        var tracker = SwipeTracker(threshold: 30)
        XCTAssertNil(tracker.handle(deltaX: -20, deltaY: -40, phase: .began))
        XCTAssertNil(tracker.handle(deltaX: -20, deltaY: -40, phase: .changed))
    }
}

final class RefreshPolicyTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_000_000)

    private func snapshot(session: TimeInterval?, weekly: TimeInterval?) -> UsageSnapshot {
        UsageSnapshot(groups: [UsageGroup(
            name: "Claude",
            session: UsageMeter(percent: 10, resetsAt: session.map { now.addingTimeInterval($0) }),
            weekly: UsageMeter(percent: 10, resetsAt: weekly.map { now.addingTimeInterval($0) }))])
    }

    func testUsesBaseIntervalWhenNoResetIsSooner() {
        XCTAssertEqual(RefreshPolicy.nextDelay(now: now, snapshot: snapshot(session: 3600, weekly: 86400), base: 300), 300)
        XCTAssertEqual(RefreshPolicy.nextDelay(now: now, snapshot: nil, base: 300), 300)
        XCTAssertEqual(RefreshPolicy.nextDelay(now: now, snapshot: snapshot(session: nil, weekly: nil), base: 300), 300)
    }

    func testRefreshesJustAfterAnUpcomingReset() {
        XCTAssertEqual(RefreshPolicy.nextDelay(now: now, snapshot: snapshot(session: 60, weekly: 86400), base: 300), 65)
    }

    func testIgnoresResetsInThePastAndNeverGoesBelowMinimum() {
        XCTAssertEqual(RefreshPolicy.nextDelay(now: now, snapshot: snapshot(session: -30, weekly: nil), base: 300), 300)
        XCTAssertEqual(RefreshPolicy.nextDelay(now: now, snapshot: snapshot(session: 0.5, weekly: nil), base: 300), 5.5)
        XCTAssertEqual(RefreshPolicy.nextDelay(now: now, snapshot: snapshot(session: 0.1, weekly: nil), base: 300,
                                               resetGrace: 0, minimum: 5), 5)
    }
}

final class UsageStateTests: XCTestCase {
    private let snap = UsageSnapshot(groups: [UsageGroup(
        name: "Claude", session: UsageMeter(percent: 10, resetsAt: nil), weekly: UsageMeter(percent: 20, resetsAt: nil))])

    func testStartsLoading() {
        XCTAssertEqual(UsageState().phase, .loading)
        XCTAssertFalse(UsageState().isStale)
    }

    func testFailureWithoutDataIsFailed() {
        var state = UsageState()
        state.fail("offline")
        XCTAssertEqual(state.phase, .failed)
        XCTAssertEqual(state.lastError, "offline")
    }

    func testFailureAfterSuccessKeepsNumbersAsStale() {
        var state = UsageState()
        state.succeed(snap, at: Date(timeIntervalSince1970: 1))
        state.fail("offline")
        XCTAssertEqual(state.phase, .loaded)
        XCTAssertEqual(state.snapshot, snap)
        XCTAssertTrue(state.isStale)
        XCTAssertEqual(state.updatedAt, Date(timeIntervalSince1970: 1))
    }

    func testSuccessClearsError() {
        var state = UsageState()
        state.fail("offline")
        state.succeed(snap, at: Date(timeIntervalSince1970: 2))
        XCTAssertNil(state.lastError)
        XCTAssertFalse(state.isStale)
    }
}

final class MeterDisplayTests: XCTestCase {
    func testDisplayPercentRoundsAndClamps() {
        XCTAssertEqual(UsageMeter(percent: 14.9, resetsAt: nil).displayPercent, 15)
        XCTAssertEqual(UsageMeter(percent: -3, resetsAt: nil).displayPercent, 0)
        XCTAssertEqual(UsageMeter(percent: 140, resetsAt: nil).displayPercent, 100)
    }

    func testLevelAgreesWithTheShownNumber() {
        // 89.6 is shown as "90%", so it must be critical, not warning.
        XCTAssertEqual(UsageMeter(percent: 89.6, resetsAt: nil).level, .critical)
        XCTAssertEqual(UsageMeter(percent: 89.4, resetsAt: nil).level, .warning)
        XCTAssertEqual(UsageMeter(percent: 74.5, resetsAt: nil).level, .warning)
        XCTAssertEqual(UsageMeter(percent: 74.4, resetsAt: nil).level, .normal)
    }
}

final class HeadlineTests: XCTestCase {
    private func snapshot(_ session: Double, _ weekly: Double) -> UsageSnapshot {
        UsageSnapshot(groups: [UsageGroup(name: "Claude",
                                          session: UsageMeter(percent: session, resetsAt: nil),
                                          weekly: UsageMeter(percent: weekly, resetsAt: nil))])
    }

    func testShowsTheMostConstrainingWindow() {
        XCTAssertEqual(snapshot(15, 86).headline, Headline(percent: 86, level: .warning, window: "Weekly"))
        XCTAssertEqual(snapshot(95, 40).headline, Headline(percent: 95, level: .critical, window: "Session"))
    }

    func testTiesGoToSession() {
        XCTAssertEqual(snapshot(50.2, 49.8).headline?.window, "Session")
    }

    func testNoGroupsMeansNoHeadline() {
        XCTAssertNil(UsageSnapshot(groups: []).headline)
    }
}

final class CountdownEdgeTests: XCTestCase {
    func testBoundaries() {
        XCTAssertEqual(Countdown.format(59.9), "<1m")
        XCTAssertEqual(Countdown.format(60), "1m")
        XCTAssertEqual(Countdown.format(3599), "59m")
        XCTAssertEqual(Countdown.format(3600), "1h 0m")
        XCTAssertEqual(Countdown.format(86400), "1d 0h")
    }
}
