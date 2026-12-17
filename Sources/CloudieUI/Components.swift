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

    @Environment(\.colorScheme) private var scheme

    private var barColor: Color {
        switch meter.level {
        case .normal: return provider.accent
        case .warning: return .orange
        case .critical: return .red
        }
    }

    /// "Idle" when the window has not started (no reset time to count down to).
    private var countdown: String {
        meter.resetsAt.map { Countdown.format($0.timeIntervalSince(now)) } ?? "Idle"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Text(window.title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 4)
                Image(systemName: "clock")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
                Text(countdown)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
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
                Image(systemName: meter.level.symbol)
                    .font(.system(size: 12))
                    .foregroundStyle(meter.level.color)
                    .accessibilityLabel(meter.level.label)
            }
            .monospacedDigit()
            TickBar(percent: meter.displayPercent, filled: barColor)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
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
        .accessibilityValue("\(meter.displayPercent) percent used, \(meter.level.label), resets in \(countdown)")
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
        .keyboardShortcut(direction == .next ? .rightArrow : .leftArrow, modifiers: [])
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
                    .help("Showing the last good numbers. Refresh failed: \(staleMessage ?? "unknown error")")
                    .accessibilityLabel("Out of date. Refresh failed.")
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

/// One segment of the provider switcher. The selection pill slides between segments;
/// hover fades in the provider's gradient.
struct ProviderSegment: View {
    let provider: ProviderID
    let isSelected: Bool
    let isHovering: Bool
    let namespace: Namespace.ID
    let onSelect: () -> Void
    let onHover: (Bool) -> Void

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 8) {
                ProviderMark(provider: provider)
                    .frame(width: 13, height: 13)
                    .frame(width: 26, height: 26)
                    .background(Circle().fill(scheme == .dark ? Color.white.opacity(0.16) : Color.white.opacity(0.95)))
                Text(provider.displayName)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
            }
            .fixedSize()
            .frame(maxWidth: .infinity, minHeight: 36)
            .background {
                ZStack {
                    if isSelected {
                        Capsule()
                            .fill(.white.opacity(scheme == .dark ? 0.12 : 0.62))
                            .shadow(color: .black.opacity(0.08), radius: 4, y: 1)
                            .matchedGeometryEffect(id: "selection", in: namespace)
                    }
                    LinearGradient(colors: provider.gradientColors,
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                        .opacity(isHovering ? (scheme == .dark ? 0.50 : 0.80) : 0)
                        .clipShape(Capsule())
                }
            }
            .animation(.easeOut(duration: 0.2), value: isHovering)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover(perform: onHover)
        .accessibilityLabel("\(provider.displayName) usage")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

/// Round glass button that opens Refresh / Quit.
struct MoreMenu: View {
    let onRefresh: () -> Void
    let onQuit: () -> Void

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Menu {
            Button("Refresh", action: onRefresh)
            Divider()
            Button("Quit Cloudie", action: onQuit).keyboardShortcut("q")
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.primary.opacity(0.7))
                .frame(width: 36, height: 36)
                .background(Circle().fill(.white.opacity(scheme == .dark ? 0.10 : 0.55)))
                .overlay(Circle().strokeBorder(.white.opacity(scheme == .dark ? 0.2 : 0.8), lineWidth: 1))
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel("More options")
    }
}
