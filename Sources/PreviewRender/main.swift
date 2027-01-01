// Dev tool: renders the popover and brand artwork to PNGs for visual review (no mouse needed).
// Usage: swift run PreviewRender <output-dir>
import SwiftUI
import AppKit
import CloudieCore
import CloudieUI

@MainActor
func writePNG<V: View>(_ view: V, name: String, in dir: URL, scale: CGFloat = 2) throws {
    let renderer = ImageRenderer(content: view)
    renderer.scale = scale
    guard let image = renderer.cgImage else { throw CocoaError(.fileWriteUnknown) }
    let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!
    try png.write(to: dir.appendingPathComponent("\(name).png"))
    print("wrote \(name).png")
}

// MARK: Popover

@MainActor
func renderPopover(_ name: String, in dir: URL, dark: Bool,
                   claude: Double = 15, weekly: Double = 86,
                   selected: ProviderID = .claude, hovered: ProviderID? = nil, page: Int = 0,
                   liveAntigravity: Bool = false, risingFrom: Double? = nil) async throws {
    // isSample: false so the Claude card looks like the live app; numbers are still fake.
    let claudeStore = UsageStore(provider: MockUsageProvider(sessionPercent: claude, weeklyPercent: weekly, isSample: false),
                                 autoStart: false)
    // liveAntigravity asks the running Antigravity app, to check the real provider end to end.
    let antiProvider: UsageProvider = liveAntigravity ? AntigravityUsageProvider() : SampleAntigravityProvider()
    let antiStore = UsageStore(provider: antiProvider, autoStart: false)
    await claudeStore.refresh()
    await antiStore.refresh()
    let codexStore = UsageStore(provider: CodexUsageProvider(), autoStart: false)
    if selected == .codex { await codexStore.refresh() }   // live, like liveAntigravity

    // risingFrom: the session percent an hour ago, to show the "full at" forecast.
    let historyFile = FileManager.default.temporaryDirectory.appendingPathComponent("cloudie-preview-forecast.json")
    try? FileManager.default.removeItem(at: historyFile)
    defer { try? FileManager.default.removeItem(at: historyFile) }
    let history = HistoryStore(file: historyFile)
    if let risingFrom, let group = claudeStore.state.snapshot?.groups.first {
        let past = UsageSnapshot(groups: [UsageGroup(name: group.name, windows: [
            UsageWindow(.session, meter: UsageMeter(percent: risingFrom, resetsAt: nil))])])
        history.record(past, from: .claude, at: Date().addingTimeInterval(-3600))
    }

    let view = UsagePopoverView(claude: claudeStore, antigravity: antiStore, codex: codexStore,
                                initial: PopoverState(selected: selected, hovered: hovered, pages: [selected: page]),
                                history: history)
        // Stand-in for the popover window's frosted material, which ImageRenderer cannot draw.
        .background(dark ? Color(white: 0.20) : Color(red: 0.86, green: 0.89, blue: 0.91))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .padding(20)
        .background(LinearGradient(colors: dark ? [Color(white: 0.08), Color(white: 0.14)]
                                                : [Color(red: 0.62, green: 0.70, blue: 0.74), Color(red: 0.80, green: 0.84, blue: 0.85)],
                                   startPoint: .top, endPoint: .bottom))
        .environment(\.colorScheme, dark ? .dark : .light)
    try writePNG(view, name: name, in: dir)
}

// MARK: Brand

struct MenuBarStrip: View {
    let dark: Bool
    let items: [(Int?, UsageLevel)]
    var body: some View {
        HStack(spacing: 14) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                MenuBarMark(percent: item.0, mood: MascotMood(level: item.1))
                    .colorInvert(dark)
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 28)
        .background(dark ? Color(white: 0.16) : Color(white: 0.93))
    }
}

extension View {
    // The real menu bar tints the template image; here we emulate it for light/dark bars.
    func colorInvert(_ on: Bool) -> some View { on ? AnyView(self.colorInvert()) : AnyView(self) }
}

struct BrandSheet: View {
    func label(_ text: String) -> some View {
        Text(text).font(.system(size: 22, weight: .medium)).foregroundStyle(Color(white: 0.15))
    }

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(white: 0.99), Color(red: 0.93, green: 0.95, blue: 0.98)],
                           startPoint: .top, endPoint: .bottom)
            VStack(spacing: 6) {
                Text("Cloudie App Icon & Brand Identity Kit")
                    .font(.system(size: 52, weight: .bold))
                Text("A cloud mascot whose mood follows how much quota is used")
                    .font(.system(size: 26))
                    .foregroundStyle(Color(white: 0.25))
            }
            .offset(y: -400)

            HStack(alignment: .center, spacing: 70) {
                VStack(spacing: 16) {
                    AppIconArt().frame(width: 1024, height: 1024).scaleEffect(0.5).frame(width: 512, height: 512)
                    label("Primary App Icon")
                }
                VStack(alignment: .leading, spacing: 56) {
                    HStack(alignment: .top, spacing: 70) {
                        VStack(spacing: 14) {
                            VStack(spacing: 0) {
                                MenuBarStrip(dark: false, items: [(15, .normal), (82, .warning), (96, .critical)])
                                MenuBarStrip(dark: true, items: [(15, .normal), (82, .warning), (96, .critical)])
                            }
                            .scaleEffect(2.0)
                            .frame(width: 300, height: 120)
                            label("Menu Bar Icon · 3 moods")
                        }
                        VStack(spacing: 14) {
                            AppIconArt(dark: true).frame(width: 1024, height: 1024).scaleEffect(0.2).frame(width: 205, height: 205)
                            label("Dark Mode App Icon")
                        }
                        VStack(spacing: 14) {
                            MascotStampArt().scaleEffect(0.5).frame(width: 220, height: 220)
                            label("Mascot Stamp")
                        }
                    }
                    HStack(alignment: .top, spacing: 70) {
                        VStack(spacing: 14) {
                            HStack(spacing: 18) {
                                MascotView(mood: .happy).frame(width: 110)
                                MascotView(mood: .neutral).frame(width: 110)
                                MascotView(mood: .worried).frame(width: 110)
                            }
                            label("Moods: on track · high · near limit")
                        }
                        VStack(spacing: 14) {
                            HStack(spacing: 18) {
                                ForEach(ProviderID.allCases) { provider in
                                    Text(provider.displayName)
                                        .font(.system(size: 22, weight: .semibold))
                                        .padding(.horizontal, 22).padding(.vertical, 12)
                                        .background(LinearGradient(colors: provider.gradientColors,
                                                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                                                    in: Capsule())
                                }
                            }
                            label("Provider gradients")
                        }
                    }
                }
            }
            .offset(y: 50)
        }
        .frame(width: 1800, height: 1012)
    }
}

@MainActor
func renderBrand(in dir: URL) throws {
    try writePNG(AppIconArt(), name: "AppIcon-1024", in: dir, scale: 1)
    try writePNG(AppIconArt(dark: true), name: "AppIcon-dark-1024", in: dir, scale: 1)
    try writePNG(MascotStampArt(), name: "mascot-stamp", in: dir, scale: 2)
    let moods: [(Int?, UsageLevel)] = [(0, .normal), (15, .normal), (46, .normal), (82, .warning), (100, .critical), (nil, .normal)]
    // Real size on a retina menu bar (2x) and a 8x close-up for checking the artwork.
    try writePNG(MenuBarStrip(dark: false, items: moods), name: "menubar-real-light", in: dir, scale: 2)
    try writePNG(MenuBarStrip(dark: true, items: moods), name: "menubar-real-dark", in: dir, scale: 2)
    try writePNG(MenuBarStrip(dark: false, items: [moods[2], moods[3], moods[4]]).scaleEffect(4).frame(width: 1150, height: 112),
                 name: "menubar-closeup", in: dir, scale: 2)
    // Widgets at their real sizes: fresh, near the limit, and out of date.
    let now = Date()
    func widget(_ provider: ProviderID, _ percent: Int, _ level: UsageLevel, stale: Bool = false) -> WidgetProviderSnapshot {
        WidgetProviderSnapshot(provider: provider, percentUsed: percent, windowTitle: "Session", level: level,
                               resetsAt: now.addingTimeInterval(7_500), updatedAt: now, isStale: stale)
    }
    let trio = [widget(.claude, 42, .normal), widget(.antigravity, 92, .critical), widget(.codex, 8, .normal, stale: true)]
    try writePNG(HStack(spacing: 16) {
        UsageWidgetView(snapshots: trio, isMedium: false, now: now).padding(16).frame(width: 170, height: 170).background(.white)
        UsageWidgetView(snapshots: trio, isMedium: true, now: now).padding(16).frame(width: 364, height: 170).background(.white)
        UsageWidgetView(snapshots: [], isMedium: false, now: now).padding(16).frame(width: 170, height: 170).background(.white)
    }.padding(16).background(Color(white: 0.8)), name: "widgets", in: dir)

    // History window with made-up points, to review the chart.
    let file = FileManager.default.temporaryDirectory.appendingPathComponent("cloudie-preview-history.json")
    try? FileManager.default.removeItem(at: file)
    let history = HistoryStore(file: file)
    for hour in 0..<20 {
        let snapshot = UsageSnapshot(groups: [UsageGroup(
            name: "Claude",
            session: UsageMeter(percent: Double((hour % 5) * 18 + 6), resetsAt: nil),
            weekly: UsageMeter(percent: Double(hour * 2 + 10), resetsAt: nil))])
        history.record(snapshot, from: .claude, at: Date().addingTimeInterval(Double(hour - 20) * 3600))
    }
    try writePNG(HistoryView(store: history).background(Color.white), name: "history", in: dir)
    try? FileManager.default.removeItem(at: file)
    try writePNG(BrandSheet(), name: "BrandKit", in: dir, scale: 1)
    // The exact template images handed to the status item, to check their transparent margins.
    for percent in [2, 46, 100] {
        let image = MenuBarIcon.image(percent: percent, level: .normal)
        var rect = CGRect(origin: .zero, size: image.size)
        guard let cg = image.cgImage(forProposedRect: &rect, context: nil, hints: nil) else { continue }
        let png = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:])!
        try png.write(to: dir.appendingPathComponent("menubar-template-\(percent).png"))
        print("wrote menubar-template-\(percent).png (\(image.size.width)x\(image.size.height)pt)")
    }
}

@main
struct Main {
    @MainActor
    static func main() async throws {
        guard CommandLine.arguments.count > 1 else {
            print("usage: PreviewRender <output-dir>"); return
        }
        let dir = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try await renderPopover("claude-light", in: dir, dark: false)
        try await renderPopover("claude-hover-light", in: dir, dark: false, hovered: .claude)
        try await renderPopover("antigravity-hover-light", in: dir, dark: false, selected: .antigravity, hovered: .antigravity)
        try await renderPopover("codex-live-light", in: dir, dark: false, selected: .codex)
        try await renderPopover("claude-forecast-light", in: dir, dark: false, claude: 70, risingFrom: 30)
        try await renderPopover("antigravity-live-light", in: dir, dark: false, selected: .antigravity, liveAntigravity: true)
        try await renderPopover("antigravity-page2-light", in: dir, dark: false, selected: .antigravity, page: 1, liveAntigravity: true)
        try await renderPopover("claude-dark", in: dir, dark: true, hovered: .claude)
        try await renderPopover("claude-critical-light", in: dir, dark: false, claude: 95, weekly: 82)
        try renderBrand(in: dir)
    }
}
