import XCTest
@testable import CloudieCore

final class CodexTests: XCTestCase {
    private func parse(_ json: String) throws -> UsageSnapshot { try CodexRateLimitParser.parse(Data(json.utf8)) }

    func testPaidPlanHasSessionAndWeekly() throws {
        let snapshot = try parse(#"""
        {"id":2,"result":{"rateLimits":{"limitId":"codex","limitName":null,
         "primary":{"usedPercent":12,"windowDurationMins":300,"resetsAt":1800000000},
         "secondary":{"usedPercent":40,"windowDurationMins":10080,"resetsAt":1800500000}}}}
        """#)
        XCTAssertEqual(snapshot.groups, [UsageGroup(
            name: "Codex", session: UsageMeter(percent: 12, resetsAt: Date(timeIntervalSince1970: 1_800_000_000)),
            weekly: UsageMeter(percent: 40, resetsAt: Date(timeIntervalSince1970: 1_800_500_000)))])
    }

    func testFreePlanHasOneMonthlyWindowAndNoDuplicateGroup() throws {
        let limits = #"{"limitId":"codex","primary":{"usedPercent":0,"windowDurationMins":43200,"resetsAt":1800097063},"secondary":null}"#
        let snapshot = try parse(#"{"id":2,"result":{"rateLimits":\#(limits),"rateLimitsByLimitId":{"codex":\#(limits)}}}"#)
        XCTAssertEqual(snapshot.groups.count, 1)
        XCTAssertEqual(snapshot.groups[0].windows.map(\.title), ["Monthly"])
    }

    func testExtraLimitsBecomePages() throws {
        let snapshot = try parse(#"""
        {"id":2,"result":{"rateLimits":{"limitId":"codex","primary":{"usedPercent":1,"windowDurationMins":300}},
         "rateLimitsByLimitId":{"other":{"limitId":"other","limitName":"Other model","primary":{"usedPercent":9,"windowDurationMins":1440}}}}}
        """#)
        XCTAssertEqual(snapshot.groups.map(\.name), ["Codex", "Other model"])
        XCTAssertEqual(snapshot.groups[1].windows[0].title, "1-day")
    }

    func testErrorsAreReported() {
        XCTAssertThrowsError(try parse(#"{"id":2,"error":{"code":-1,"message":"not signed in"}}"#)) {
            XCTAssertEqual($0 as? UsageError, .codex("not signed in"))
        }
        XCTAssertThrowsError(try parse("junk"))
        XCTAssertThrowsError(try parse(#"{"id":2,"result":{"rateLimits":{"primary":null}}}"#))
    }

    private func exchange(_ script: String, timeout: TimeInterval = 5) async throws -> String {
        let data = try await CodexAppServer.exchange(executable: URL(fileURLWithPath: "/bin/sh"), arguments: ["-c", script],
                                                     lines: ["hello"], responseID: 2, timeout: timeout)
        return String(decoding: data, as: UTF8.self)
    }

    func testExchangeSkipsOtherMessages() async throws {
        let answer = try await exchange(#"read l; echo '{"id":1}'; echo '{"id":2,"method":"ask"}'; echo '{"id":2,"result":1}'; sleep 5"#)
        XCTAssertEqual(answer, #"{"id":2,"result":1}"#)
    }

    func testSilentServerTimesOut() async {
        do {
            _ = try await exchange("exec sleep 5", timeout: 0.3)
            XCTFail("expected an error")
        } catch {
            XCTAssertEqual(error as? UsageError, .codex("Codex did not answer."))
        }
    }
}
