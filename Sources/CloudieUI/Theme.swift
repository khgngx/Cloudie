import SwiftUI
import CloudieCore

/// Brand colours and icons per provider. Orange for Claude, blue for Antigravity, green for Codex.
extension ProviderID {
    var accent: Color {
        switch self {
        case .claude: return Color(red: 0.93, green: 0.45, blue: 0.20)
        case .antigravity: return Color(red: 0.25, green: 0.45, blue: 0.95)
        case .codex: return Color(red: 0.08, green: 0.58, blue: 0.48)
        }
    }

    public var gradientColors: [Color] {
        switch self {
        case .claude:
            return [Color(red: 1.00, green: 0.80, blue: 0.52), Color(red: 0.98, green: 0.58, blue: 0.34)]
        case .antigravity:
            return [Color(red: 0.62, green: 0.80, blue: 1.00), Color(red: 0.42, green: 0.55, blue: 0.97)]
        case .codex:
            return [Color(red: 0.66, green: 0.92, blue: 0.82), Color(red: 0.32, green: 0.74, blue: 0.64)]
        }
    }
}

extension UsageLevel {
    var label: String {
        switch self {
        case .normal: return "On track"
        case .warning: return "Running high"
        case .critical: return "Near limit"
        }
    }

    var color: Color {
        switch self {
        case .normal: return .green
        case .warning: return .orange
        case .critical: return .red
        }
    }

    var symbol: String {
        switch self {
        case .normal: return "checkmark.circle.fill"
        case .warning: return "exclamationmark.circle.fill"
        case .critical: return "exclamationmark.triangle.fill"
        }
    }
}

/// Soft diagonal gradient with a light bloom, cross-faded between providers.
struct ProviderGlow: View {
    let provider: ProviderID
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let strength = scheme == .dark ? 0.30 : 0.62
        ZStack {
            LinearGradient(colors: provider.gradientColors.map { $0.opacity(strength) },
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            RadialGradient(colors: [.white.opacity(scheme == .dark ? 0.10 : 0.55), .clear],
                           center: .topTrailing, startRadius: 4, endRadius: 190)
        }
    }
}
