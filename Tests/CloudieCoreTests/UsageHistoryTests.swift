import XCTest
@testable import CloudieCore

final class UsageHistoryTests: XCTestCase {
    private func makeTempURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("cloudie-history-\(UUID().uuidString).json")
    }

    private func makeSnapshot(session: Double, weekly: Double) -> UsageSnapshot {
        UsageSnapshot(groups: [
            UsageGroup(
                name: "Default",
                session: UsageMeter(percent: session, resetsAt: nil),
                weekly: UsageMeter(percent: weekly, resetsAt: nil)
            )
        ])
    }

    func testRecordAndFilterSamples() {
        let store = UsageHistoryStore(fileURL: nil)
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)

        store.record(provider: .claude, snapshot: makeSnapshot(session: 12, weekly: 40), at: t0)
        store.record(provider: .claude, snapshot: makeSnapshot(session: 28, weekly: 45), at: t0.addingTimeInterval(300))

        let sessionSamples = store.samples(for: .claude, group: "Default", window: "Session")
        XCTAssertEqual(sessionSamples.count, 2)
        XCTAssertEqual(sessionSamples.map(\.percent), [12, 28])

        let antigravitySamples = store.samples(for: .antigravity, group: "Default", window: "Session")
        XCTAssertTrue(antigravitySamples.isEmpty)
    }

    func testRetentionPrunesExpiredSamples() {
        let store = UsageHistoryStore(fileURL: nil, retention: 3600)
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)

        store.record(provider: .claude, snapshot: makeSnapshot(session: 10, weekly: 20), at: t0)
        store.record(provider: .claude, snapshot: makeSnapshot(session: 50, weekly: 30), at: t0.addingTimeInterval(4000))

        let remaining = store.samples(for: .claude, group: "Default", window: "Session")
        XCTAssertEqual(remaining.count, 1)
        XCTAssertEqual(remaining.first?.percent, 50)
    }

    func testMaxSamplesBoundsGrowth() {
        let store = UsageHistoryStore(fileURL: nil, maxSamples: 4)
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)

        for i in 0..<5 {
            store.record(provider: .claude, snapshot: makeSnapshot(session: Double(i * 10), weekly: 0), at: t0.addingTimeInterval(Double(i * 60)))
        }

        XCTAssertEqual(store.allSamples.count, 4)
    }

    func testPersistenceSurvivesReload() {
        let url = makeTempURL()
        defer { try? FileManager.default.removeItem(at: url) }
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)

        let writer = UsageHistoryStore(fileURL: url)
        writer.record(provider: .claude, snapshot: makeSnapshot(session: 33, weekly: 66), at: t0)

        let reader = UsageHistoryStore(fileURL: url)
        let loaded = reader.samples(for: .claude, group: "Default", window: "Session")
        XCTAssertEqual(loaded.count, 1)
        XCTAssertEqual(loaded.first?.percent, 33)
    }

    func testCorruptFileIsIgnoredWithoutCrashing() throws {
        let url = makeTempURL()
        defer { try? FileManager.default.removeItem(at: url) }
        try Data("not-valid-json".utf8).write(to: url)

        let store = UsageHistoryStore(fileURL: url)
        XCTAssertTrue(store.allSamples.isEmpty)
    }
}
