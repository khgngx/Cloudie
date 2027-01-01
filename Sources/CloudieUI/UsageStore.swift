import Foundation
import AppKit
import CloudieCore

/// Owns one provider's usage state and keeps it fresh:
/// - fetches on an interval, and again just after the soonest reset (RefreshPolicy);
/// - refetches when the Mac wakes from sleep;
/// - overlapping refresh calls share one request, so an older response can never
///   overwrite a newer one;
/// - a failed refresh keeps the last good numbers (shown as stale).
@MainActor
public final class UsageStore: ObservableObject {
    @Published public private(set) var state = UsageState()

    private let provider: UsageProvider
    public var isSample: Bool { provider.isSample }
    private var refreshInterval: TimeInterval
    private var isActive = true
    private let cache: SnapshotCache?
    private let clock: () -> Date
    private var loop: Task<Void, Never>?
    private var inFlight: Task<Void, Never>?
    private var wakeObserver: NSObjectProtocol?

    /// Called for every fresh, real reading (never sample data).
    public var onSnapshot: ((UsageSnapshot) -> Void)?

    /// `autoStart: false` lets tests drive `refresh()` by hand.
    public init(provider: UsageProvider, refreshInterval: TimeInterval = 300,
                autoStart: Bool = true, cache: SnapshotCache? = nil, clock: @escaping () -> Date = Date.init) {
        self.provider = provider
        self.refreshInterval = refreshInterval
        self.clock = clock
        self.cache = cache
        if let saved = cache?.load(now: clock()) { state.restore(saved.snapshot, at: saved.updatedAt) }
        if autoStart { start() }
    }

    deinit {
        loop?.cancel()
        if let wakeObserver { NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver) }
    }

    /// Applies the settings: a new interval restarts the countdown, and a switched-off
    /// provider stops fetching until it is switched on again.
    public func configure(interval: TimeInterval, isActive: Bool) {
        guard interval != refreshInterval || isActive != self.isActive else { return }
        refreshInterval = interval
        self.isActive = isActive
        guard loop != nil || wakeObserver != nil else { return }
        loop?.cancel()
        loop = nil
        if isActive { startLoop() }
    }

    /// Menu bar headline (most constraining window). nil until data arrives.
    public var headline: Headline? { state.snapshot?.headline }

    public func refresh() async {
        guard isActive else { return }
        if let inFlight {
            await inFlight.value
            return
        }
        let task = Task { [provider, clock] in
            do {
                let snapshot = try await provider.fetch()
                self.state.succeed(snapshot, at: clock())
                if !provider.isSample {
                    self.cache?.save(SavedUsage(snapshot: snapshot, updatedAt: clock()))
                    self.onSnapshot?(snapshot)
                }
            } catch {
                self.state.fail(error.localizedDescription)
            }
        }
        inFlight = task
        await task.value
        inFlight = nil
    }

    private func refreshAndNextDelay() async -> TimeInterval {
        await refresh()
        return RefreshPolicy.nextDelay(now: clock(), snapshot: state.snapshot, base: refreshInterval)
    }

    private func startLoop() {
        loop = Task { [weak self] in
            while !Task.isCancelled {
                guard let delay = await self?.refreshAndNextDelay() else { return }
                try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            }
        }
    }

    private func start() {
        startLoop()
        // Task.sleep does not advance while the Mac sleeps; refresh on wake instead.
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { await self?.refresh() }
        }
    }
}
