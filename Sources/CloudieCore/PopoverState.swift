import Foundation

public enum PageDirection: Equatable, Sendable {
    case previous, next
}

/// UI state of the popover, kept free of SwiftUI so the switching rules are unit-tested:
/// which provider is selected, which is hovered (drives the tint), and which group page
/// each provider shows.
public struct PopoverState: Equatable, Sendable {
    public private(set) var selected: ProviderID
    public private(set) var hovered: ProviderID?
    public private(set) var lastDirection: PageDirection = .next
    private var pages: [ProviderID: Int]

    public init(selected: ProviderID = .claude, hovered: ProviderID? = nil, pages: [ProviderID: Int] = [:]) {
        self.selected = selected
        self.hovered = hovered
        self.pages = pages
    }

    /// The provider whose colours the popover shows: hover previews, otherwise the selection.
    public var tint: ProviderID { hovered ?? selected }

    public mutating func select(_ provider: ProviderID) {
        selected = provider
    }

    /// Hover events can arrive out of order (enter B before leave A); leaving only clears
    /// the hover if it still belongs to that provider.
    public mutating func setHover(_ provider: ProviderID, inside: Bool) {
        if inside {
            hovered = provider
        } else if hovered == provider {
            hovered = nil
        }
    }

    /// Called when the popover closes: the pointer may leave without an exit event.
    public mutating func clearHover() {
        hovered = nil
    }

    /// Current page for a provider, clamped to the groups that exist now.
    public func page(for provider: ProviderID, groupCount: Int) -> Int {
        guard groupCount > 0 else { return 0 }
        return min(max(pages[provider] ?? 0, 0), groupCount - 1)
    }

    public func canTurn(_ direction: PageDirection, groupCount: Int) -> Bool {
        let current = page(for: selected, groupCount: groupCount)
        let target = direction == .next ? current + 1 : current - 1
        return groupCount > 0 && (0..<groupCount).contains(target)
    }

    /// Turns the selected provider's page. No wrap-around; returns false at either end.
    @discardableResult
    public mutating func turnPage(_ direction: PageDirection, groupCount: Int) -> Bool {
        guard canTurn(direction, groupCount: groupCount) else { return false }
        let current = page(for: selected, groupCount: groupCount)
        pages[selected] = direction == .next ? current + 1 : current - 1
        lastDirection = direction
        return true
    }
}

/// Turns a stream of trackpad scroll events into at most one page turn per gesture.
public struct SwipeTracker: Equatable, Sendable {
    public enum Phase: Equatable, Sendable { case began, changed, ended }

    public let threshold: Double
    private var accumulated: Double = 0
    private var fired = false

    public init(threshold: Double = 30) {
        self.threshold = threshold
    }

    /// `deltaX` follows the content: fingers moving left give a negative delta, which means
    /// "show the next page" (like flicking a card away to the left).
    public mutating func handle(deltaX: Double, deltaY: Double, phase: Phase) -> PageDirection? {
        switch phase {
        case .began:
            accumulated = 0
            fired = false
        case .ended:
            accumulated = 0
            fired = false
            return nil
        case .changed:
            break
        }
        // Mostly-vertical movement is a scroll, not a swipe.
        guard !fired, abs(deltaX) > abs(deltaY) else { return nil }
        accumulated += deltaX
        if accumulated <= -threshold {
            fired = true
            return .next
        }
        if accumulated >= threshold {
            fired = true
            return .previous
        }
        return nil
    }
}

/// When to fetch next: on the regular interval, or just after the soonest reset, so the
/// countdown does not sit at "now" with old numbers for minutes.
public enum RefreshPolicy {
    public static func nextDelay(now: Date, snapshot: UsageSnapshot?, base: TimeInterval,
                                 resetGrace: TimeInterval = 5, minimum: TimeInterval = 5) -> TimeInterval {
        let upcoming = (snapshot?.groups ?? [])
            .flatMap { [$0.session.resetsAt, $0.weekly.resetsAt] }
            .compactMap { $0 }
            .filter { $0 > now }
        guard let soonest = upcoming.min() else { return base }
        return max(minimum, min(base, soonest.timeIntervalSince(now) + resetGrace))
    }
}
