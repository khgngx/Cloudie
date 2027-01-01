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

@MainActor
final class SettingsPreferencesTests: XCTestCase {
    private var defaults: UserDefaults!

    override func setUp() async throws {
        defaults = UserDefaults(suiteName: "SettingsPreferencesTests")
        defaults.removePersistentDomain(forName: "SettingsPreferencesTests")
    }

    func testDefaultsMatchPreviousBehaviour() {
        let preferences = Preferences(defaults: defaults, isCodexInstalled: false)
        XCTAssertEqual(preferences.thresholds, .standard)
        XCTAssertEqual(preferences.refreshMinutes, 5)
        XCTAssertEqual(preferences.hotkey, .controlOptionC)
        XCTAssertEqual(preferences.enabledProviders, [.claude, .antigravity])
        XCTAssertEqual(Preferences(defaults: defaults, isCodexInstalled: true).enabledProviders, ProviderID.allCases)
    }

    func testChoicesPersist() {
        let preferences = Preferences(defaults: defaults, isCodexInstalled: false)
        preferences.thresholds = LevelThresholds(warning: 60, critical: 80)!
        preferences.refreshMinutes = 15
        preferences.hotkey = .off
        preferences.setEnabled(false, .claude)
        let reloaded = Preferences(defaults: defaults, isCodexInstalled: false)
        XCTAssertEqual(reloaded.thresholds.warning, 60)
        XCTAssertEqual(reloaded.refreshMinutes, 15)
        XCTAssertEqual(reloaded.hotkey, .off)
        XCTAssertEqual(reloaded.enabledProviders, [.antigravity])
    }

    func testInvalidValuesAreRefused() {
        let preferences = Preferences(defaults: defaults, isCodexInstalled: false)
        preferences.refreshMinutes = 0
        XCTAssertEqual(preferences.refreshMinutes, 5)
        preferences.setEnabled(false, .claude)
        preferences.setEnabled(false, .antigravity)
        XCTAssertEqual(preferences.enabledProviders, [.antigravity])
    }
}
