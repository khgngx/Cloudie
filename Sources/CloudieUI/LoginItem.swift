import Foundation
import ServiceManagement

/// Seam over SMAppService so the toggle's behaviour is testable.
public protocol LoginItemService {
    var status: SMAppService.Status { get }
    func register() throws
    func unregister() throws
}

extension SMAppService: LoginItemService {}

/// "Launch at login". The state is always read back from the system, which the user can also
/// change in System Settings.
@MainActor
public final class LoginItem: ObservableObject {
    @Published public private(set) var isOn = false
    @Published public private(set) var message: String?
    private let service: LoginItemService

    public init(service: LoginItemService = SMAppService.mainApp) {
        self.service = service
        refresh()
    }

    public func refresh() {
        isOn = service.status == .enabled || service.status == .requiresApproval
        message = service.status == .requiresApproval
            ? "Allow Cloudie in System Settings → General → Login Items." : nil
    }

    public func set(_ on: Bool) {
        do {
            if on { try service.register() } else { try service.unregister() }
            refresh()
        } catch {
            refresh()
            message = "Couldn't change the login item: \(error.localizedDescription)"
        }
    }
}
