import XCTest
@testable import CloudieCore

final class GlobalHotkeyTests: XCTestCase {
    func testDefaultConfigIsEnabled() {
        let config = GlobalHotkeyConfig.default
        XCTAssertTrue(config.isEnabled)
        XCTAssertEqual(config.keyCode, GlobalHotkeyConfig.defaultKeyCode)
        XCTAssertEqual(config.modifiers, GlobalHotkeyConfig.defaultModifiers)
    }

    func testConflictStatusReportsConflictMessage() {
        let status = GlobalHotkeyStatus.conflict(code: -9878)
        XCTAssertTrue(status.message.lowercased().contains("already in use"))
    }

    func testDisabledStatusReportsDisabledMessage() {
        let status = GlobalHotkeyStatus.disabled
        XCTAssertTrue(status.message.lowercased().contains("disabled"))
    }

    func testChoicesAreDistinctAndOffIsDisabled() {
        XCTAssertFalse(HotkeyChoice.off.config.isEnabled)
        let active = HotkeyChoice.allCases.filter { $0 != .off }.map(\.config)
        XCTAssertTrue(active.allSatisfy(\.isEnabled))
        XCTAssertEqual(Set(active.map { "\($0.keyCode)-\($0.modifiers)" }).count, active.count)
    }

    func testOnlyFailuresAreProblems() {
        XCTAssertTrue(GlobalHotkeyStatus.conflict(code: 1).isProblem)
        XCTAssertTrue(GlobalHotkeyStatus.failed(code: 1).isProblem)
        XCTAssertFalse(GlobalHotkeyStatus.registered.isProblem)
        XCTAssertFalse(GlobalHotkeyStatus.disabled.isProblem)
    }
}
