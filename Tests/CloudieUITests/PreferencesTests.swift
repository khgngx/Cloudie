import XCTest
@testable import CloudieUI
import CloudieCore

@MainActor
final class PreferencesTests: XCTestCase {
    private var defaults: UserDefaults!

    override func setUp() async throws {
        defaults = UserDefaults(suiteName: "PreferencesTests")
        defaults.removePersistentDomain(forName: "PreferencesTests")
    }

    func testMenuBarChoicePersists() {
        XCTAssertEqual(Preferences(defaults: defaults).menuBarMetric, .highest)
        Preferences(defaults: defaults).menuBarMetric = .weekly
        XCTAssertEqual(Preferences(defaults: defaults).menuBarMetric, .weekly)
    }
}
