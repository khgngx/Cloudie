import XCTest
@testable import CloudieCore

final class LevelThresholdsTests: XCTestCase {
    func testRejectsInvalidValues() {
        XCTAssertNil(LevelThresholds(warning: 90, critical: 90))
        XCTAssertNil(LevelThresholds(warning: 0, critical: 90))
        XCTAssertNil(LevelThresholds(warning: 50, critical: 101))
    }

    func testCustomThresholdsChangeTheLevel() throws {
        let strict = try XCTUnwrap(LevelThresholds(warning: 50, critical: 60))
        XCTAssertEqual(UsageLevel(percent: 55, thresholds: strict), .warning)
        XCTAssertEqual(UsageLevel(percent: 60, thresholds: strict), .critical)
        XCTAssertEqual(UsageLevel(percent: 55), .normal)
    }

    func testOnlyEnabledProvidersCanBeSelected() {
        var state = PopoverState()
        state.setAvailable([.antigravity])
        XCTAssertEqual(state.selected, .antigravity)
        XCTAssertFalse(state.swipe(.previous, groupCount: 1))
        state.select(.claude)
        XCTAssertEqual(state.selected, .antigravity)
    }
}
