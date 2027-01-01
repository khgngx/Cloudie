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
    private let refreshInterval: TimeInterval
    private let clock: () -> Date
    private let history: UsageHistoryStore?
    private let providerID: ProviderID?
    private var loop: Task<Void, Never>?
    private var inFlight: Task<Void, Never>?
    private var wakeObserver: NSObjectProtocol?

    /// `autoStart: false` lets tests drive `refresh()` by hand.
    public init(provider: UsageProvider, refreshInterval: TimeInterval = 300,
                autoStart: Bool = true, clock: @escaping () -> Date = Date.init,
                history: UsageHistoryStore? = nil, providerID: ProviderID? = nil) {
        self.provider = provider
        self.refreshInterval = refreshInterval
        self.clock = clock
        self.history = history
        self.providerID = providerID
        if autoStart { start() }
    }

    deinit {
        loop?.cancel()
        if let wakeObserver { NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver) }
    }

    /// Menu bar headline (most constraining window). nil until data arrives.
    public var headline: Headline? { state.snapshot?.headline }

    public func refresh() async {
        if let inFlight {
            await inFlight.value
            return
        }
        let task = Task { [provider, clock, history, providerID] in
            do {
                let snapshot = try await provider.fetch()
                let now = clock()
                self.state.succeed(snapshot, at: now)
                if !provider.isSample, let history, let providerID {
                    history.record(provider: providerID, snapshot: snapshot, at: now)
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

    private func start() {
        loop = Task { [weak self] in
            while !Task.isCancelled {
                guard let delay = await self?.refreshAndNextDelay() else { return }
                try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            }
        }
        // Task.sleep does not advance while the Mac sleeps; refresh on wake instead.
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { await self?.refresh() }
        }
    }
}
