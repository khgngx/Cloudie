import SwiftUI
import CloudieCore

/// Widget content: one provider when small, up to three side by side when medium.
public struct UsageWidgetView: View {
    let snapshots: [WidgetProviderSnapshot]
    let isMedium: Bool
    let now: Date

    public init(snapshots: [WidgetProviderSnapshot], isMedium: Bool, now: Date) {
        self.snapshots = snapshots
        self.isMedium = isMedium
        self.now = now
    }

    public var body: some View {
        if snapshots.isEmpty {
            VStack(spacing: 8) {
                MascotView().frame(width: 52)
                Text("Open Cloudie to load usage")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            HStack(spacing: 14) {
                ForEach(snapshots.prefix(isMedium ? 3 : 1), id: \.provider) { column($0) }
            }
        }
    }

    private func column(_ snapshot: WidgetProviderSnapshot) -> some View {
        let isStale = snapshot.isStale(at: now)
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 5) {
                ProviderMark(provider: snapshot.provider).frame(width: 12, height: 12)
                Text(snapshot.provider.displayName)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            if !isMedium {
                Spacer(minLength: 0)
                MascotView(mood: MascotMood(level: snapshot.level)).frame(width: 44)
            }
            Spacer(minLength: 0)
            HStack(alignment: .firstTextBaseline, spacing: 1) {
                Text("\(snapshot.percentUsed)").font(.system(size: 30, weight: .light))
                Text("%").font(.system(size: 13)).foregroundStyle(.secondary)
            }
            .monospacedDigit()
            .opacity(isStale ? 0.45 : 1)
            TickBar(percent: snapshot.percentUsed,
                    filled: snapshot.level == .normal ? snapshot.provider.accent : snapshot.level.color, count: 14)
            Group {
                if isStale {
                    Label("Out of date", systemImage: "exclamationmark.arrow.triangle.2.circlepath")
                        .foregroundStyle(.orange)
                } else if let resetsAt = snapshot.resetsAt {
                    Text("\(snapshot.windowTitle) · \(Countdown.format(resetsAt.timeIntervalSince(now)))")
                        .foregroundStyle(.secondary)
                } else {
                    Text(snapshot.windowTitle).foregroundStyle(.secondary)
                }
            }
            .font(.system(size: 10.5))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(snapshot.provider.displayName) \(snapshot.windowTitle)")
        .accessibilityValue("\(snapshot.percentUsed) percent used\(isStale ? ", out of date" : "")")
    }
}
