import SwiftUI
import CloudieCore

/// The settings window's content.
public struct SettingsView: View {
    @ObservedObject var loginItem: LoginItem

    @ObservedObject var preferences: Preferences

    public init(loginItem: LoginItem, preferences: Preferences) {
        self.preferences = preferences
        self.loginItem = loginItem
    }

    /// A change that would make the pair invalid is ignored.
    private var warning: Binding<Int> {
        Binding(get: { preferences.thresholds.warning }, set: {
            if let next = LevelThresholds(warning: $0, critical: preferences.thresholds.critical) {
                preferences.thresholds = next
            }
        })
    }

    private var critical: Binding<Int> {
        Binding(get: { preferences.thresholds.critical }, set: {
            if let next = LevelThresholds(warning: preferences.thresholds.warning, critical: $0) {
                preferences.thresholds = next
            }
        })
    }

    public var body: some View {
        Form {
            Section("General") {
                Toggle("Launch at login", isOn: Binding(get: { loginItem.isOn }, set: { loginItem.set($0) }))
                if let message = loginItem.message {
                    Text(message).font(.caption).foregroundStyle(.secondary)
                }
            }
            Section("Shortcut") {
                Picker("Open Cloudie", selection: $preferences.hotkey) {
                    ForEach(HotkeyChoice.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                if preferences.hotkeyStatus.isProblem {
                    Label(preferences.hotkeyStatus.message, systemImage: "exclamationmark.triangle")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }
            Section("Providers") {
                ForEach(ProviderID.allCases) { provider in
                    Toggle(provider.displayName, isOn: Binding(
                        get: { preferences.enabledProviders.contains(provider) },
                        set: { preferences.setEnabled($0, provider) }))
                    .disabled(preferences.enabledProviders == [provider])
                }
                Picker("Refresh every", selection: $preferences.refreshMinutes) {
                    ForEach(Preferences.refreshChoices, id: \.self) { Text("\($0) min").tag($0) }
                }
            }
            Section("Levels") {
                Stepper("Warning at \(preferences.thresholds.warning)%", value: warning, in: 5...95, step: 5)
                Stepper("Critical at \(preferences.thresholds.critical)%", value: critical, in: 10...100, step: 5)
            }
            Section("Menu bar") {
                Picker("Show", selection: $preferences.menuBarMetric) {
                    ForEach(MenuBarMetric.allCases, id: \.self) { Text($0.title).tag($0) }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 380)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear { loginItem.refresh() }
    }
}
