import SwiftUI

/// The settings window's content.
public struct SettingsView: View {
    @ObservedObject var loginItem: LoginItem

    public init(loginItem: LoginItem) {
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
        }
        .formStyle(.grouped)
        .frame(width: 380)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear { loginItem.refresh() }
    }
}
