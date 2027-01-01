import XCTest
import ServiceManagement
@testable import CloudieUI

private final class FakeService: LoginItemService {
    var status: SMAppService.Status = .notRegistered
    var error: Error?
    func register() throws { if let error { throw error }; status = .enabled }
    func unregister() throws { if let error { throw error }; status = .notRegistered }
}

private struct Denied: LocalizedError { var errorDescription: String? { "denied" } }

@MainActor
final class LoginItemTests: XCTestCase {
    func testToggleFollowsSystemState() {
        let service = FakeService()
        let item = LoginItem(service: service)
        XCTAssertFalse(item.isOn)
        item.set(true)
        XCTAssertTrue(item.isOn)
        service.status = .notRegistered   // changed in System Settings
        item.refresh()
        XCTAssertFalse(item.isOn)
    }

    func testFailureIsShownAndStateStaysTrue() {
        let service = FakeService()
        service.error = Denied()
        let item = LoginItem(service: service)
        item.set(true)
        XCTAssertFalse(item.isOn)
        XCTAssertEqual(item.message, "Couldn't change the login item: denied")
    }

    func testApprovalNeededExplainsWhere() {
        let service = FakeService()
        service.status = .requiresApproval
        let item = LoginItem(service: service)
        XCTAssertTrue(item.isOn)
        XCTAssertNotNil(item.message)
    }
}
