import AppKit
import SwiftUI

/// A single reusable titled window. The app has no Dock icon, so it must activate itself
/// for the window to come to the front.
@MainActor
final class AppWindow {
    private var window: NSWindow?
    private let title: String
    private let content: () -> AnyView

    init(title: String, content: @escaping () -> AnyView) {
        self.title = title
        self.content = content
    }

    func show() {
        if window == nil {
            let window = NSWindow(contentViewController: NSHostingController(rootView: content()))
            window.title = title
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.isReleasedWhenClosed = false
            window.center()
            self.window = window
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}
