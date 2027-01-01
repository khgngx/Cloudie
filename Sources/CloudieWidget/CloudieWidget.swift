import SwiftUI
import WidgetKit
import CloudieCore
import CloudieUI

struct UsageEntry: TimelineEntry {
    let date: Date
    let snapshots: [WidgetProviderSnapshot]
}

/// Reads what the app last wrote. The widget itself never touches the network or a token.
struct UsageTimeline: TimelineProvider {
    private static let example = [WidgetProviderSnapshot(
        provider: .claude, percentUsed: 42, windowTitle: "Session", level: .normal,
        resetsAt: Date().addingTimeInterval(7_200), updatedAt: Date(), isStale: false)]

    func placeholder(in context: Context) -> UsageEntry { UsageEntry(date: Date(), snapshots: Self.example) }

    func getSnapshot(in context: Context, completion: @escaping (UsageEntry) -> Void) {
        let saved = WidgetSnapshotStore.load()
        completion(UsageEntry(date: Date(), snapshots: saved.isEmpty && context.isPreview ? Self.example : saved))
    }

    /// One entry every 5 minutes keeps the countdown and the "out of date" mark current even if
    /// the app has quit; the app also reloads the timeline after each refresh.
    func getTimeline(in context: Context, completion: @escaping (Timeline<UsageEntry>) -> Void) {
        let saved = WidgetSnapshotStore.load(), now = Date()
        let entries = (0..<12).map { UsageEntry(date: now.addingTimeInterval(Double($0) * 300), snapshots: saved) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

struct UsageEntryView: View {
    let entry: UsageEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        let content = UsageWidgetView(snapshots: entry.snapshots, isMedium: family == .systemMedium, now: entry.date)
        if #available(macOS 14.0, *) {
            content.containerBackground(.background, for: .widget)
        } else {
            content.padding().background(.background)
        }
    }
}

@main
struct CloudieWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "CloudieUsage", provider: UsageTimeline()) { UsageEntryView(entry: $0) }
            .configurationDisplayName("AI usage")
            .description("How much of your AI coding quota is used.")
            .supportedFamilies([.systemSmall, .systemMedium])
    }
}
