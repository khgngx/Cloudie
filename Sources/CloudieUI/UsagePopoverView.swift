import SwiftUI
import AppKit
import CloudieCore

public struct UsagePopoverView: View {
    @ObservedObject var claude: UsageStore
    @ObservedObject var antigravity: UsageStore
    @ObservedObject var codex: UsageStore
    /// All switching/paging rules live in PopoverState (unit-tested); the view only renders it.
    @State private var ui: PopoverState
    @State private var swipe = SwipeTracker()
    @State private var scrollMonitor: Any?
    @Namespace private var selectionNamespace
    @Environment(\.colorScheme) private var scheme

    /// Fixed so the window never resizes when switching: a menu bar window grows upwards,
    /// which pushed the provider switch out of reach.
    private static let contentHeight: CGFloat = 124
    private let onSettings: () -> Void
    private let history: HistoryStore?
    private let onHistory: () -> Void
    @ObservedObject private var preferences: Preferences
    private let springy = Animation.spring(response: 0.45, dampingFraction: 0.86)

    /// `initial` lets previews and the PNG renderer show a state without a mouse.
    public init(claude: UsageStore, antigravity: UsageStore, codex: UsageStore,
                initial: PopoverState = PopoverState(),
                preferences: Preferences? = nil, history: HistoryStore? = nil,
                onHistory: @escaping () -> Void = {},
                onSettings: @escaping () -> Void = {}) {
        self.onHistory = onHistory
        let preferences = preferences ?? Preferences()
        self.preferences = preferences
        self.onSettings = onSettings
        self.history = history
        self.claude = claude
        self.antigravity = antigravity
        self.codex = codex
        var state = initial
        state.setAvailable(preferences.enabledProviders)
        _ui = State(initialValue: state)
    }

    private func store(for provider: ProviderID) -> UsageStore {
        switch provider {
        case .claude: return claude
        case .antigravity: return antigravity
        case .codex: return codex
        }
    }

    private var groupCount: Int { store(for: ui.selected).state.snapshot?.groups.count ?? 0 }

    public var body: some View {
        VStack(spacing: 10) {
            header
            content
                .frame(height: Self.contentHeight, alignment: .top)
                .contentShape(Rectangle())
                .gesture(swipeGesture)
            Divider().opacity(0.6)
            TimelineView(.periodic(from: .now, by: 30)) { context in
                FooterBar(updatedAt: store(for: ui.selected).state.updatedAt,
                          now: context.date,
                          onRefresh: { Task { await store(for: ui.selected).refresh() } },
                          onHistory: onHistory,
                          onSettings: onSettings,
                          onQuit: { NSApplication.shared.terminate(nil) })
            }
        }
        .padding(12)
        .background(arrowKeys)
        .focusRingHidden()
        .frame(width: 312)
        .background {
            // One continuous tinted pane; the window's own material shows through underneath.
            ZStack {
                ForEach(ProviderID.allCases) { provider in
                    ProviderGlow(provider: provider).opacity(provider == ui.tint ? 1 : 0)
                }
            }
            .animation(.easeInOut(duration: 0.4), value: ui.tint)
        }
        .environment(\.levelThresholds, preferences.thresholds)
        .onReceive(preferences.$enabledProviders) { ui.setAvailable($0) }
        .onAppear(perform: installScrollMonitor)
        .onDisappear {
            removeScrollMonitor()
            ui.clearHover()
        }
    }

    private var header: some View {
        // Full width so the two equal segments sit exactly centred in the popover.
        HStack(spacing: 0) {
            ForEach(ui.available) { provider in
                ProviderSegment(
                    provider: provider,
                    isSelected: ui.selected == provider,
                    isHovering: ui.hovered == provider,
                    namespace: selectionNamespace,
                    onSelect: { withAnimation(springy) { ui.select(provider) } },
                    onHover: { inside in ui.setHover(provider, inside: inside) })
            }
        }
        .padding(SwitcherMetrics.inset)
        .background(
            RoundedRectangle(cornerRadius: SwitcherMetrics.trackRadius, style: .continuous)
                .fill(scheme == .dark ? Color.white.opacity(0.07) : Color.black.opacity(0.06)))
    }

    @ViewBuilder
    private var content: some View {
        let store = store(for: ui.selected)
        switch store.state.phase {
        case .loading:
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed:
            Label(store.state.lastError ?? "Could not load usage.", systemImage: "exclamationmark.triangle")
                .font(.system(size: 12))
                .foregroundStyle(.red)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .padding(.horizontal, 6)
        case .loaded:
            if let snapshot = store.state.snapshot, !snapshot.groups.isEmpty {
                pager(snapshot: snapshot, store: store)
            }
        }
    }

    private func pager(snapshot: UsageSnapshot, store: UsageStore) -> some View {
        let count = snapshot.groups.count
        let page = ui.page(for: ui.selected, groupCount: count)
        let group = snapshot.groups[page]
        let offset: CGFloat = ui.lastDirection == .next ? 36 : -36
        return TimelineView(.periodic(from: .now, by: 1)) { context in
            VStack(spacing: 6) {
                GroupHeader(name: group.name,
                            isSample: store.isSample,
                            isStale: store.state.isStale,
                            staleMessage: store.state.lastError,
                            tokensUsed: snapshot.tokensUsed,
                            forecast: forecast(for: group, store: store, now: context.date),
                            page: page,
                            pageCount: count,
                            onTurn: turnPage)
                HStack(spacing: 8) {
                    ForEach(group.windows) { window in
                        MeterTile(provider: ui.selected, window: window, now: context.date)
                    }
                }
            }
            // A new provider or page slides in from the side it was swiped from.
            .id("\(ui.selected.rawValue)-\(page)")
            .transition(.asymmetric(
                insertion: .offset(x: offset).combined(with: .opacity),
                removal: .offset(x: -offset).combined(with: .opacity)))
        }
    }

    private func forecast(for group: UsageGroup, store: UsageStore, now: Date) -> QuotaPredictor.Prediction? {
        guard let history, let updatedAt = store.state.updatedAt, !store.state.isStale else { return nil }
        return QuotaPredictor.sessionForecast(history: history.history, provider: ui.selected, group: group,
                                              updatedAt: updatedAt, now: now)
    }

    /// Mouse drag across the content: fingers/pointer moving left shows what is to the right.
    private var swipeGesture: some Gesture {
        DragGesture(minimumDistance: 24).onEnded { value in
            let dx = value.translation.width
            guard abs(dx) > 40, abs(dx) > abs(value.translation.height) else { return }
            swipe(dx < 0 ? .next : .previous)
        }
    }

    /// ← / → do the same as a swipe. Hidden buttons, because .onKeyPress needs macOS 14.
    private var arrowKeys: some View {
        ZStack {
            Button("") { swipe(.previous) }.keyboardShortcut(.leftArrow, modifiers: [])
            Button("") { swipe(.next) }.keyboardShortcut(.rightArrow, modifiers: [])
        }
        .opacity(0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Swipe / arrow key: next group page, or the neighbouring provider tab.
    private func swipe(_ direction: PageDirection) {
        withAnimation(springy) { _ = ui.swipe(direction, groupCount: groupCount) }
    }

    /// Pager buttons only turn pages within the current provider.
    private func turnPage(_ direction: PageDirection) {
        withAnimation(springy) { _ = ui.turnPage(direction, groupCount: groupCount) }
    }

    /// Two-finger trackpad swipes arrive as scroll events, which SwiftUI gestures do not see.
    private func installScrollMonitor() {
        guard scrollMonitor == nil else { return }
        scrollMonitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { event in
            let phase: SwipeTracker.Phase?
            if event.phase.contains(.began) {
                phase = .began
            } else if event.phase.contains(.changed) {
                phase = .changed
            } else if event.phase.contains(.ended) || event.phase.contains(.cancelled) {
                phase = .ended
            } else {
                phase = nil   // momentum and plain mouse-wheel events are not swipes
            }
            if let phase,
               let direction = swipe.handle(deltaX: Double(event.scrollingDeltaX),
                                            deltaY: Double(event.scrollingDeltaY), phase: phase) {
                swipe(direction)
            }
            return event
        }
    }

    private func removeScrollMonitor() {
        if let scrollMonitor { NSEvent.removeMonitor(scrollMonitor) }
        scrollMonitor = nil
    }
}
