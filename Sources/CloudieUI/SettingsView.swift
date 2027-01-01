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

    public var body: some View {
        Form {
            Section("General") {
                Toggle("Launch at login", isOn: Binding(get: { loginItem.isOn }, set: { loginItem.set($0) }))
                if let message = loginItem.message {
                    Text(message).font(.caption).foregroundStyle(.secondary)
                }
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
