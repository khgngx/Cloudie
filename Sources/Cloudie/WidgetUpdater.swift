import Combine
import Foundation
import WidgetKit
import CloudieCore
import CloudieUI

/// Writes the widgets' data after each change and asks WidgetKit to redraw.
@MainActor
final class WidgetUpdater {
    private var cancellables = Set<AnyCancellable>()
    private var last: [WidgetProviderSnapshot]?

    init(stores: [(ProviderID, UsageStore)], preferences: Preferences) {
        let changes = stores.map { $0.1.objectWillChange } + [preferences.objectWillChange]
        // Debounced: read the values after they have changed, and write once per burst.
        Publishers.MergeMany(changes)
            .debounce(for: .seconds(1), scheduler: RunLoop.main)
            .sink { [weak self] in self?.update(stores, preferences) }
            .store(in: &cancellables)
    }

    private func update(_ stores: [(ProviderID, UsageStore)], _ preferences: Preferences) {
        let snapshots = stores.filter { preferences.enabledProviders.contains($0.0) }.compactMap { provider, store in
            WidgetProviderSnapshot(provider: provider, state: store.state, metric: preferences.menuBarMetric,
                                   thresholds: preferences.thresholds)
        }
        guard snapshots != last else { return }
        do {
            try WidgetSnapshotStore.save(snapshots)
            last = snapshots
            WidgetCenter.shared.reloadAllTimelines()
        } catch {
            NSLog("Cloudie: could not update widgets: %@", error.localizedDescription)
        }
    }
}
