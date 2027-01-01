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
}
