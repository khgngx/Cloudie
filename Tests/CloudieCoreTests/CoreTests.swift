import XCTest
@testable import CloudieCore

final class CountdownTests: XCTestCase {
    func testFormats() {
        XCTAssertEqual(Countdown.format(-5), "now")
        XCTAssertEqual(Countdown.format(0), "now")
        XCTAssertEqual(Countdown.format(30), "<1m")
        XCTAssertEqual(Countdown.format(12 * 60), "12m")
        XCTAssertEqual(Countdown.format(2 * 3600 + 14 * 60), "2h 14m")
        XCTAssertEqual(Countdown.format(3 * 86400 + 4 * 3600), "3d 4h")
    }
}

final class UsageLevelTests: XCTestCase {
    func testBands() {
        XCTAssertEqual(UsageLevel(percent: 0), .normal)
        XCTAssertEqual(UsageLevel(percent: 74.9), .normal)
        XCTAssertEqual(UsageLevel(percent: 75), .warning)
        XCTAssertEqual(UsageLevel(percent: 89.9), .warning)
        XCTAssertEqual(UsageLevel(percent: 90), .critical)
        XCTAssertEqual(UsageLevel(percent: 100), .critical)
    }
}

final class ParserTests: XCTestCase {
    private func json(_ s: String) -> Data { Data(s.utf8) }

    func testParsesPreciseValuesAndDates() throws {
        let snap = try UsageResponseParser.parse(json("""
        {"five_hour":{"utilization":15.0,"utilization_precise":14.9,"resets_at":"2026-12-17T07:50:00+00:00"},
         "seven_day":{"utilization":86.0,"resets_at":"2026-12-17T13:00:00.123+00:00"}}
        """))
        XCTAssertEqual(snap.groups[0].windows[0].meter.percent, 14.9)
        XCTAssertEqual(snap.groups[0].windows[1].meter.percent, 86.0)   // falls back to rounded value
        XCTAssertEqual(snap.groups[0].windows[0].meter.resetsAt, ISO8601DateFormatter().date(from: "2026-12-17T07:50:00+00:00"))
        XCTAssertNotNil(snap.groups[0].windows[1].meter.resetsAt)       // fractional seconds accepted
        XCTAssertNil(snap.tokensUsed)
    }

    func testNullWindowAndClamping() throws {
        let snap = try UsageResponseParser.parse(json("""
        {"five_hour":null,"seven_day":{"utilization":140,"resets_at":null}}
        """))
        XCTAssertEqual(snap.groups[0].windows[0].meter.percent, 0)
        XCTAssertNil(snap.groups[0].windows[0].meter.resetsAt)
        XCTAssertEqual(snap.groups[0].windows[1].meter.percent, 100)
        XCTAssertNil(snap.groups[0].windows[1].meter.resetsAt)
    }

    func testRejectsUnexpectedShapes() {
        XCTAssertThrowsError(try UsageResponseParser.parse(json("{}")))
        XCTAssertThrowsError(try UsageResponseParser.parse(json("not json")))
    }
}

final class CredentialsTests: XCTestCase {
    func testParsesAndDetectsExpiry() throws {
        let c = try ClaudeCredentials.parse(Data("""
        {"claudeAiOauth":{"accessToken":"t","expiresAt":1000000}}
        """.utf8))
        XCTAssertEqual(c.accessToken, "t")
        XCTAssertTrue(c.isExpired(now: Date(timeIntervalSince1970: 2000)))
        XCTAssertFalse(c.isExpired(now: Date(timeIntervalSince1970: 500)))
    }

    func testMissingTokenThrows() {
        XCTAssertThrowsError(try ClaudeCredentials.parse(Data("{}".utf8)))
        XCTAssertThrowsError(try ClaudeCredentials.parse(Data("{\"claudeAiOauth\":{\"accessToken\":\"\"}}".utf8)))
    }
}

final class SecurityToolCredentialStoreTests: XCTestCase {
    private func store(status: Int32, output: String) -> SecurityToolCredentialStore {
        SecurityToolCredentialStore { executable, arguments in
            XCTAssertEqual(executable.path, "/usr/bin/security")
            XCTAssertEqual(arguments, ["find-generic-password", "-s", "Claude Code-credentials", "-w"])
            return (status, Data(output.utf8))
        }
    }

    func testReadsTokenFromToolOutput() throws {
        // `security -w` ends its output with a newline.
        let creds = try store(status: 0, output: "{\"claudeAiOauth\":{\"accessToken\":\"t\"}}\n").load()
        XCTAssertEqual(creds.accessToken, "t")
    }

    func testMissingItemMeansNoCredentials() {
        XCTAssertThrowsError(try store(status: 44, output: "").load()) {
            XCTAssertEqual($0 as? UsageError, .noCredentials)
        }
    }

    func testOtherFailuresAreKeychainErrors() {
        XCTAssertThrowsError(try store(status: 51, output: "").load()) {
            XCTAssertEqual($0 as? UsageError, .keychain("security exited with status 51"))
        }
    }

    func testRunProcessReturnsStatusAndOutput() throws {
        let result = try SecurityToolCredentialStore.runProcess(
            URL(fileURLWithPath: "/bin/sh"), ["-c", "printf hi; exit 3"], timeout: 5)
        XCTAssertEqual(result.status, 3)
        XCTAssertEqual(String(decoding: result.output, as: UTF8.self), "hi")
    }

    func testRunProcessTimesOut() {
        XCTAssertThrowsError(try SecurityToolCredentialStore.runProcess(
            URL(fileURLWithPath: "/bin/sleep"), ["5"], timeout: 0.2)) {
            XCTAssertEqual($0 as? UsageError, .keychain("timed out reading the Keychain"))
        }
    }
}
