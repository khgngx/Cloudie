import XCTest
@testable import CloudieUI
import CloudieCore

private struct TestError: LocalizedError {
    var errorDescription: String? { "offline" }
}

/// Returns scripted results in order and counts calls. Each fetch waits a little so
/// overlapping refreshes really overlap.
private actor Script {
    var results: [Result<UsageSnapshot, Error>]
    var calls = 0
    init(_ results: [Result<UsageSnapshot, Error>]) { self.results = results }
    func next() -> Result<UsageSnapshot, Error> {
        calls += 1
        return results.count > 1 ? results.removeFirst() : results[0]
    }
}

private struct ScriptedProvider: UsageProvider {
    let script: Script
    func fetch() async throws -> UsageSnapshot {
        try await Task.sleep(nanoseconds: 50_000_000)
        return try await script.next().get()
    }
}

private func snapshot(_ session: Double) -> UsageSnapshot {
    UsageSnapshot(groups: [UsageGroup(name: "Claude",
                                      session: UsageMeter(percent: session, resetsAt: nil),
                                      weekly: UsageMeter(percent: 10, resetsAt: nil))])
}

@MainActor
final class UsageStoreTests: XCTestCase {
    func testOverlappingRefreshesShareOneRequest() async {
        let script = Script([.success(snapshot(15))])
        let store = UsageStore(provider: ScriptedProvider(script: script), autoStart: false)
        async let first: Void = store.refresh()
        async let second: Void = store.refresh()
        _ = await (first, second)
        let calls = await script.calls
        XCTAssertEqual(calls, 1)
        XCTAssertEqual(store.state.snapshot, snapshot(15))
    }

    func testSwitchedOffProviderDoesNotFetch() async {
        let script = Script([.success(snapshot(1))])
        let store = UsageStore(provider: ScriptedProvider(script: script), autoStart: false)
        store.configure(interval: 60, isActive: false)
        await store.refresh()
        let calls = await script.calls
        XCTAssertEqual(calls, 0)
        store.configure(interval: 60, isActive: true)
        await store.refresh()
        XCTAssertEqual(store.headline?.percent, 10)   // weekly, the fuller window
    }

    func testFailureKeepsLastNumbersAsStale() async {
        let script = Script([.success(snapshot(15)), .failure(TestError())])
        let store = UsageStore(provider: ScriptedProvider(script: script), autoStart: false)
        await store.refresh()
        await store.refresh()
        XCTAssertEqual(store.state.phase, .loaded)
        XCTAssertTrue(store.state.isStale)
        XCTAssertEqual(store.state.snapshot, snapshot(15))
        XCTAssertEqual(store.headline?.percent, 15)
    }

    func testFailureWithoutDataShowsError() async {
        let store = UsageStore(provider: ScriptedProvider(script: Script([.failure(TestError())])), autoStart: false)
        await store.refresh()
        XCTAssertEqual(store.state.phase, .failed)
        XCTAssertEqual(store.state.lastError, "offline")
        XCTAssertNil(store.headline)
    }

    func testRecoversAfterFailure() async {
        let script = Script([.failure(TestError()), .success(snapshot(40))])
        let store = UsageStore(provider: ScriptedProvider(script: script), autoStart: false)
        await store.refresh()
        await store.refresh()
        XCTAssertFalse(store.state.isStale)
        XCTAssertEqual(store.headline?.percent, 40)
    }

    func testUpdatedAtUsesInjectedClock() async {
        let fixed = Date(timeIntervalSince1970: 42)
        let store = UsageStore(provider: ScriptedProvider(script: Script([.success(snapshot(1))])),
                               autoStart: false, clock: { fixed })
        await store.refresh()
        XCTAssertEqual(store.state.updatedAt, fixed)
    }
}
