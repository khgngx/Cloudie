import XCTest
@testable import CloudieUI
import CloudieCore

@MainActor
final class HistoryStoreTests: XCTestCase {
    func testSurvivesRestartAndKeepsCorruptFileAside() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("history.json")
        let snapshot = UsageSnapshot(groups: [UsageGroup(
            name: "Claude", session: UsageMeter(percent: 5, resetsAt: nil),
            weekly: UsageMeter(percent: 6, resetsAt: nil))])

        HistoryStore(file: file).record(snapshot, from: .claude)
        XCTAssertEqual(HistoryStore(file: file).history.samples.count, 2)

        try Data("junk".utf8).write(to: file)
        XCTAssertTrue(HistoryStore(file: file).history.samples.isEmpty)
        XCTAssertTrue(FileManager.default.fileExists(atPath: file.path + ".corrupt"))
    }
}
