import SwiftUI
import CloudieCore

/// Thin vertical tick meter. Filled ticks = share of the quota USED.
struct TickBar: View {
    let percent: Int
    let filled: Color
    var height: CGFloat = 6
    var count: Int = 20

    var body: some View {
        let fraction = Double(min(max(percent, 0), 100)) / 100
        HStack(spacing: 2) {
            ForEach(0..<count, id: \.self) { index in
                Capsule()
                    .fill(Double(index) + 0.5 <= fraction * Double(count)
                          ? AnyShapeStyle(filled)
                          : AnyShapeStyle(Color.primary.opacity(0.12)))
            }
        }
        .frame(height: height)
    }
}

/// Frosted tile for one quota window:
/// row 1: window title + countdown, row 2: big "% used" + status icon, row 3: tick meter.
struct MeterTile: View {
    let provider: ProviderID
    let window: UsageWindow
    let now: Date

    private var meter: UsageMeter { window.meter }
    @Environment(\.levelThresholds) private var thresholds
    private var level: UsageLevel { meter.level(thresholds) }

    @Environment(\.colorScheme) private var scheme

    private var barColor: Color {
        switch level {
        case .normal: return provider.accent
        case .warning: return .orange
        case .critical: return .red
        }
    }

    /// "Idle" when the window has not started (no reset time to count down to).
    private var countdown: String {
        meter.resetsAt.map { Countdown.format($0.timeIntervalSince(now)) } ?? "Idle"
    }

    private func titleRow(showClock: Bool) -> some View {
        HStack(spacing: 4) {
            Text(window.title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(showClock ? 1 : 0.85)
            Spacer(minLength: 4)
            if showClock {
                Image(systemName: "clock")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            Text(countdown)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .fixedSize()
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Long titles drop the clock glyph first, then shrink slightly,
            // so the title is never cut off.
            ViewThatFits(in: .horizontal) {
                titleRow(showClock: true)
                titleRow(showClock: false)
            }
            HStack(alignment: .firstTextBaseline, spacing: 1) {
                Text("\(meter.displayPercent)")
                    .font(.system(size: 30, weight: .light))
                    .contentTransition(.numericText())
                Text("%")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                Text("used")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
                    .padding(.leading, 3)
                Spacer(minLength: 0)
                Image(systemName: level.symbol)
                    .font(.system(size: 12))
                    .foregroundStyle(level.color)
                    .accessibilityLabel(level.label)
            }
            .monospacedDigit()
            TickBar(percent: meter.displayPercent, filled: barColor)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
            shape
                .fill(.white.opacity(scheme == .dark ? 0.08 : 0.52))
                .overlay(shape.strokeBorder(
                    LinearGradient(colors: [.white.opacity(scheme == .dark ? 0.30 : 0.95), .white.opacity(0.10)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: 1))
                .shadow(color: .black.opacity(0.06), radius: 6, y: 2)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(window.spoken)
        .accessibilityValue("\(meter.displayPercent) percent used, \(level.label), resets in \(countdown)")
    }
}

private struct LevelThresholdsKey: EnvironmentKey {
    static let defaultValue = LevelThresholds.standard
}

extension EnvironmentValues {
    var levelThresholds: LevelThresholds {
        get { self[LevelThresholdsKey.self] }
        set { self[LevelThresholdsKey.self] = newValue }
    }
}

/// Small round chevron button for paging between groups.
struct PageArrow: View {
    let direction: PageDirection
    let enabled: Bool
    let action: () -> Void

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Button(action: action) {
            Image(systemName: direction == .next ? "chevron.right" : "chevron.left")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(.primary.opacity(0.75))
                .frame(width: 22, height: 22)
                .background(Circle().fill(.white.opacity(scheme == .dark ? 0.10 : 0.6)))
                .overlay(Circle().strokeBorder(.white.opacity(scheme == .dark ? 0.15 : 0.8), lineWidth: 1))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.35)
        .accessibilityLabel(direction == .next ? "Next group" : "Previous group")
    }
}

/// Caption row above the tiles: group name and badges on the left, pager on the right.
struct GroupHeader: View {
    let name: String
    let isSample: Bool
    let isStale: Bool
    let staleMessage: String?
    let tokensUsed: Int?
    /// When the session runs out at the recent pace, if that is before it resets.
    let forecast: QuotaPredictor.Prediction?
    let page: Int
    let pageCount: Int
    let onTurn: (PageDirection) -> Void

    var body: some View {
        HStack(spacing: 6) {
            Text(name)
                .font(.system(size: 12, weight: .semibold))
                .lineLimit(1)
            if isSample {
                Text("Sample")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(.primary.opacity(0.08), in: Capsule())
                    .accessibilityLabel("Sample data, not real usage")
            }
            if isStale {
                Image(systemName: "exclamationmark.arrow.triangle.2.circlepath")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.orange)
                    .help(staleMessage.map { "Showing the last good numbers. Refresh failed: \($0)" }
                          ?? "Showing numbers saved last time. Refreshing…")
                    .accessibilityLabel("Out of date.")
            }
            if let forecast {
                Label("Full ~\(forecast.fullAt.formatted(date: .omitted, time: .shortened))", systemImage: "gauge.with.needle")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.primary.opacity(0.75))
                    .lineLimit(1)
                    .fixedSize()
                    .help("Session quota: \(forecast.label())")
                    .accessibilityLabel("Session quota: \(forecast.label())")
            }
            Spacer(minLength: 0)
            if let tokensUsed {
                Text("\(tokensUsed.formatted()) tokens")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            if pageCount > 1 {
                HStack(spacing: 6) {
                    PageArrow(direction: .previous, enabled: page > 0) { onTurn(.previous) }
                    HStack(spacing: 4) {
                        ForEach(0..<pageCount, id: \.self) { index in
                            Circle()
                                .fill(Color.primary.opacity(index == page ? 0.7 : 0.2))
                                .frame(width: 5, height: 5)
                        }
                    }
                    .accessibilityElement()
                    .accessibilityLabel("Group \(page + 1) of \(pageCount)")
                    PageArrow(direction: .next, enabled: page < pageCount - 1) { onTurn(.next) }
                }
            }
        }
        .frame(height: 22)
        .padding(.horizontal, 4)
    }
}

/// Corner radii shared by the switcher track and its selection, so the two stay concentric
/// (inner radius = outer radius - inset), the way the Weather popover's cards are drawn.
enum SwitcherMetrics {
    static let inset: CGFloat = 3
    static let trackRadius: CGFloat = 12
    static var selectionRadius: CGFloat { trackRadius - inset }
    static let segmentHeight: CGFloat = 30
}

/// One segment of the provider switcher. The selection slides between segments;
/// hover fades in the provider's gradient.
struct ProviderSegment: View {
    let provider: ProviderID
    let isSelected: Bool
    let isHovering: Bool
    let namespace: Namespace.ID
    let onSelect: () -> Void
    let onHover: (Bool) -> Void

    @Environment(\.colorScheme) private var scheme

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: SwitcherMetrics.selectionRadius, style: .continuous)
    }

    var body: some View {
        Button(action: onSelect) {
            // Icon and label are centred as one unit inside an equal-width segment.
            HStack(spacing: 6) {
                ProviderMark(provider: provider)
                    .frame(width: 13, height: 13)
                Text(provider.displayName)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(isSelected ? .primary : .secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity)
            .frame(height: SwitcherMetrics.segmentHeight)
            .background {
                ZStack {
                    if isSelected {
                        shape
                            .fill(.white.opacity(scheme == .dark ? 0.14 : 0.75))
                            .shadow(color: .black.opacity(0.10), radius: 3, y: 1)
                            .matchedGeometryEffect(id: "selection", in: namespace)
                    }
                    LinearGradient(colors: provider.gradientColors,
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                        .opacity(isHovering ? (scheme == .dark ? 0.45 : 0.70) : 0)
                        .clipShape(shape)
                }
            }
            .animation(.easeOut(duration: 0.2), value: isHovering)
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .onHover(perform: onHover)
        .accessibilityLabel("\(provider.displayName) usage")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

/// Plain footer row, like "Open Weather": last update on the left, actions on the right.
struct FooterBar: View {
    let updatedAt: Date?
    let now: Date
    let onRefresh: () -> Void
    let onHistory: () -> Void
    let onSettings: () -> Void
    let onQuit: () -> Void

    private var updatedText: String {
        guard let updatedAt else { return "Not updated yet" }
        let elapsed = now.timeIntervalSince(updatedAt)
        return elapsed < 60 ? "Updated just now" : "Updated \(Countdown.format(elapsed)) ago"
    }

    var body: some View {
        HStack(spacing: 12) {
            Text(updatedText)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .monospacedDigit()
            Spacer(minLength: 0)
            Button(action: onRefresh) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 11, weight: .semibold))
            }
            .help("Refresh")
            .accessibilityLabel("Refresh")
            Button(action: onHistory) {
                Image(systemName: "chart.xyaxis.line")
                    .font(.system(size: 11, weight: .semibold))
            }
            .help("Usage history")
            .accessibilityLabel("Usage history")
            Button(action: onSettings) {
                Image(systemName: "gearshape")
                    .font(.system(size: 11, weight: .semibold))
            }
            .help("Settings")
            .accessibilityLabel("Settings")
            .keyboardShortcut(",")
            Button("Quit", action: onQuit)
                .font(.system(size: 12, weight: .medium))
                .keyboardShortcut("q")
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary.opacity(0.8))
        .padding(.horizontal, 4)
        .frame(height: 20)
    }
}

extension View {
    /// Hides the blue keyboard-focus ring; the arrow keys still work through shortcuts.
    @ViewBuilder func focusRingHidden() -> some View {
        if #available(macOS 14.0, *) {
            focusEffectDisabled()
        } else {
            self
        }
    }
}
