import Foundation
import UserNotifications
import CloudieCore

/// Turns new readings into macOS notifications. Permission is asked for the first time there
/// is something to say, not at launch.
@MainActor
final class QuotaNotifier: NSObject, UNUserNotificationCenterDelegate {
    private static let key = "quotaAlerts"
    private let defaults: UserDefaults
    private var tracker: QuotaAlertTracker

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        tracker = defaults.data(forKey: Self.key)
            .flatMap { try? JSONDecoder().decode(QuotaAlertTracker.self, from: $0) } ?? QuotaAlertTracker()
        super.init()
        UNUserNotificationCenter.current().delegate = self
    }

    func handle(_ snapshot: UsageSnapshot, from provider: ProviderID) {
        let alerts = tracker.alerts(for: snapshot, provider: provider, now: Date())
        defaults.set(try? JSONEncoder().encode(tracker), forKey: Self.key)
        guard !alerts.isEmpty else { return }
        Task { await deliver(alerts) }
    }

    private func deliver(_ alerts: [QuotaAlert]) async {
        let center = UNUserNotificationCenter.current()
        do {
            guard try await center.requestAuthorization(options: [.alert, .sound]) else { return }
            for alert in alerts {
                let content = UNMutableNotificationContent()
                content.title = alert.title
                content.body = alert.message
                content.sound = .default
                try await center.add(UNNotificationRequest(identifier: UUID().uuidString,
                                                           content: content, trigger: nil))
            }
        } catch {
            NSLog("Cloudie: could not send a notification: %@", error.localizedDescription)
        }
    }

    // Show the banner even while the panel has focus.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}
