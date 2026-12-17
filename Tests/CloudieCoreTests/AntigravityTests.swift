import XCTest
@testable import CloudieCore

/// Synthetic RetrieveUserQuotaSummary bodies in the shape the live server returns.
private typealias BucketSpec = (window: String, remaining: Double?, reset: String?)

private func summary(_ groups: [(name: String, buckets: [BucketSpec])]) -> Data {
    let body: [String: Any] = ["response": [
        "description": "Within each group, models share a weekly limit and a 5-hour limit.",
        "groups": groups.map { group -> [String: Any] in
            ["displayName": group.name, "buckets": group.buckets.map { bucket -> [String: Any] in
                var json: [String: Any] = ["window": bucket.window, "displayName": "\(bucket.window) limit"]
                if let remaining = bucket.remaining { json["remainingFraction"] = remaining }
                if let reset = bucket.reset { json["resetTime"] = reset }
                return json
            }]
        },
    ]]
    return try! JSONSerialization.data(withJSONObject: body)
}

final class AntigravityQuotaParserTests: XCTestCase {
    private let weeklyReset = "2026-12-20T10:12:36Z"
    private let sessionReset = "2026-12-17T15:13:43Z"

    func testEachFamilyIsAPageWithSessionAndWeekly() throws {
        let snap = try AntigravityQuotaParser.parse(summary([
            ("Gemini Models", [("weekly", 0.0039330167, weeklyReset), ("5h", 0.9994501, sessionReset)]),
            ("Claude and GPT models", [("weekly", 0.54384875, "2026-12-23T03:59:29Z"), ("5h", 0.94436705, sessionReset)]),
        ]))
        XCTAssertEqual(snap.groups.map(\.name), ["Gemini", "Claude / GPT"])
        // Server sends weekly first; tiles are always Session then Weekly, like Claude.
        XCTAssertEqual(snap.groups[0].windows.map(\.title), ["Session", "Weekly"])
        XCTAssertEqual(snap.groups[0].windows.map(\.meter.displayPercent), [0, 100])
        XCTAssertEqual(snap.groups[1].windows.map(\.meter.displayPercent), [6, 46])
        XCTAssertEqual(snap.groups[0].windows[1].meter.resetsAt, ISO8601DateFormatter().date(from: weeklyReset))
        XCTAssertEqual(snap.groups[0].windows[0].spoken, "5-hour session")
    }

    func testMissingRemainingFractionMeansUsedUp() throws {
        // Protobuf JSON drops zero values, so an exhausted bucket has no remainingFraction.
        let snap = try AntigravityQuotaParser.parse(summary([("Gemini Models", [("weekly", nil, weeklyReset)])]))
        XCTAssertEqual(snap.groups[0].windows[0].meter.displayPercent, 100)
        XCTAssertEqual(snap.groups[0].windows[0].meter.level, .critical)
    }

    func testUnusedBucketWithoutResetTimeIsIdle() throws {
        let snap = try AntigravityQuotaParser.parse(summary([("Claude and GPT models", [("5h", 1, nil)])]))
        XCTAssertEqual(snap.groups[0].windows[0].meter.displayPercent, 0)
        XCTAssertNil(snap.groups[0].windows[0].meter.resetsAt)
    }

    func testOutOfRangeFractionsAreClamped() throws {
        let snap = try AntigravityQuotaParser.parse(summary([("Gemini Models", [("5h", 1.4, nil), ("weekly", -0.2, nil)])]))
        XCTAssertEqual(snap.groups[0].windows.map(\.meter.displayPercent), [0, 100])
    }

    func testUnknownWindowKeepsItsNameAfterSessionAndWeekly() throws {
        let snap = try AntigravityQuotaParser.parse(summary([("Gemini Models", [("monthly", 0.5, nil), ("5h", 1, nil)])]))
        XCTAssertEqual(snap.groups[0].windows.map(\.title), ["Session", "monthly limit"])
    }

    func testEmptyOrMalformedSummaryIsAnError() {
        XCTAssertThrowsError(try AntigravityQuotaParser.parse(summary([("Gemini Models", [])])))
        XCTAssertThrowsError(try AntigravityQuotaParser.parse(Data("{}".utf8)))
        XCTAssertThrowsError(try AntigravityQuotaParser.parse(Data("not json".utf8)))
    }

    func testShortNames() {
        XCTAssertEqual(AntigravityQuotaParser.shortName("Gemini Models"), "Gemini")
        XCTAssertEqual(AntigravityQuotaParser.shortName("Claude and GPT models"), "Claude / GPT")
        XCTAssertEqual(AntigravityQuotaParser.shortName("Other"), "Other")
    }
}

final class DaemonFileLocatorTests: XCTestCase {
    private var directory: URL!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("cloudie-daemon-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    private func write(_ name: String, pid: Int32, port: Int, modified: Date) throws {
        let url = directory.appendingPathComponent(name)
        let json = #"{"pid":\#(pid),"httpsPort":1,"httpPort":\#(port),"lsVersion":"2.41.1","csrfToken":"test-token"}"#
        try Data(json.utf8).write(to: url)
        try FileManager.default.setAttributes([.modificationDate: modified], ofItemAtPath: url.path)
    }

    func testPicksNewestFileWhoseProcessIsAlive() throws {
        try write("hub_1000.json", pid: 11, port: 1000, modified: Date(timeIntervalSince1970: 100))
        try write("hub_2000.json", pid: 22, port: 2000, modified: Date(timeIntervalSince1970: 300))
        try write("hub_3000.json", pid: 33, port: 3000, modified: Date(timeIntervalSince1970: 200))
        let alive: Set<Int32> = [11, 33]   // newest file (pid 22) belongs to a dead server
        let locator = DaemonFileLocator(directory: directory, isAlive: { alive.contains($0) })
        XCTAssertEqual(try locator.locate().httpPort, 3000)
    }

    func testNoLiveServerMeansAppNotRunning() throws {
        try write("hub_1000.json", pid: 11, port: 1000, modified: Date())
        let locator = DaemonFileLocator(directory: directory, isAlive: { _ in false })
        XCTAssertThrowsError(try locator.locate()) { error in
            XCTAssertEqual(error as? UsageError, .appNotRunning("Antigravity"))
        }
        let missing = DaemonFileLocator(directory: directory.appendingPathComponent("nope"), isAlive: { _ in true })
        XCTAssertThrowsError(try missing.locate())
    }

    func testIgnoresUnrelatedAndMalformedFiles() throws {
        try Data("{}".utf8).write(to: directory.appendingPathComponent("hub_bad.json"))
        try Data(#"{"pid":5,"httpPort":99999,"csrfToken":"x"}"#.utf8).write(to: directory.appendingPathComponent("hub_port.json"))
        try write("other_4000.json", pid: 44, port: 4000, modified: Date())
        let locator = DaemonFileLocator(directory: directory, isAlive: { _ in true })
        XCTAssertThrowsError(try locator.locate())
    }

    func testCurrentProcessCountsAsAlive() {
        XCTAssertTrue(DaemonFileLocator.processIsAlive(getpid()))
    }
}
