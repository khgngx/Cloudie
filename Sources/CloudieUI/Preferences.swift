import Foundation
import CloudieCore

/// The user's choices, saved as they change.
@MainActor
public final class Preferences: ObservableObject {
    private let defaults: UserDefaults

    @Published public var menuBarMetric: MenuBarMetric {
        didSet { defaults.set(menuBarMetric.rawValue, forKey: "menuBarMetric") }
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        menuBarMetric = defaults.string(forKey: "menuBarMetric").flatMap(MenuBarMetric.init) ?? .highest
    }
}
