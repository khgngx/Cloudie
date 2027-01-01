import XCTest
@testable import CloudieUI
import CloudieCore

private struct Fixed: UsageProvider {
    let result: Result<UsageSnapshot, Error>
    func fetch() async throws -> UsageSnapshot { try result.get() }
}

private struct Offline: Error {}

@MainActor
final class SnapshotCacheTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_000_000)
    private var defaults: UserDefaults!
    private var cache: SnapshotCache!
    private let snapshot = UsageSnapshot(groups: [UsageGroup(
        name: "Claude", session: UsageMeter(percent: 42, resetsAt: Date(timeIntervalSince1970: 2_000_000)),
        weekly: UsageMeter(percent: 7, resetsAt: nil))])

    override func setUp() async throws {
        defaults = UserDefaults(suiteName: "SnapshotCacheTests")
        defaults.removePersistentDomain(forName: "SnapshotCacheTests")
        cache = SnapshotCache(provider: .claude, defaults: defaults)
    }

    private func store(_ result: Result<UsageSnapshot, Error>) -> UsageStore {
        let clock = now
        return UsageStore(provider: Fixed(result: result), autoStart: false, cache: cache, clock: { clock })
    }

    func testNumbersSurviveARestartAsStale() async {
        await store(.success(snapshot)).refresh()
        let relaunched = store(.failure(Offline()))
        XCTAssertEqual(relaunched.state.snapshot, snapshot)
        XCTAssertEqual(relaunched.state.updatedAt, now)
        XCTAssertTrue(relaunched.state.isStale)
    }

    func testFreshReadingClearsStale() async {
        cache.save(SavedUsage(snapshot: snapshot, updatedAt: now))
        let relaunched = store(.success(snapshot))
        await relaunched.refresh()
        XCTAssertFalse(relaunched.state.isStale)
    }

    func testInvalidOrOldDataIsIgnored() {
        defaults.set(Data("not json".utf8), forKey: "lastUsage.claude")
        XCTAssertNil(cache.load(now: now))
        cache.save(SavedUsage(snapshot: snapshot, updatedAt: now.addingTimeInterval(-SavedUsage.maxAge - 1)))
        XCTAssertNil(cache.load(now: now))
    }
}
