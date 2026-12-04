//
//  ScanningViewModelPermissionTests.swift
//  RemasterTests
//
//  Camera permission on the scanning screen (RMSTR-12 AC 1 and 2).
//
//  ScanningViewModel resolves its PermissionServicing from Container.shared when
//  it's created, so each test registers a fake first. The fake answers the
//  permission prompt with whatever the test sets, without touching AVFoundation.
//  Each test gets its own Container.shared (FactoryTesting's .container trait).
//

import AVFoundation
import FactoryKit
import FactoryTesting
import Observation
import Synchronization
import Testing
@testable import Remaster

@MainActor
@Suite("ScanningViewModel camera permission", .container)
final class ScanningViewModelPermissionTests {
    private let permissions = FakePermissionService()

    init() {
        Container.shared.permissionService.register { [permissions] in permissions }
    }

    @Test("The camera status is the permission service's", arguments: [
        AVAuthorizationStatus.notDetermined, .denied, .restricted, .authorized,
    ])
    func statusComesFromService(_ status: AVAuthorizationStatus) {
        permissions.cameraAuthorizationStatus = status
        let viewModel = ScanningViewModel()

        #expect(viewModel.cameraAuthorizationStatus == status)
    }

    @Test("Whether the device can scan is the permission service's", arguments: [true, false])
    func scanningSupportComesFromService(_ isSupported: Bool) {
        permissions.isScanningSupported = isSupported
        let viewModel = ScanningViewModel()

        #expect(viewModel.isScanningSupported == isSupported)
    }

    @Test("Allowing the camera at the prompt makes the status authorized")
    func allowAtPrompt() async {
        permissions.cameraAuthorizationStatus = .notDetermined
        permissions.answer = .authorized
        let viewModel = ScanningViewModel()

        await viewModel.requestCameraAuthorization()

        #expect(permissions.requestCount == 1)
        #expect(viewModel.cameraAuthorizationStatus == .authorized)
    }

    @Test("Denying the camera at the prompt makes the status denied")
    func denyAtPrompt() async {
        permissions.cameraAuthorizationStatus = .notDetermined
        permissions.answer = .denied
        let viewModel = ScanningViewModel()

        await viewModel.requestCameraAuthorization()

        #expect(permissions.requestCount == 1)
        #expect(viewModel.cameraAuthorizationStatus == .denied)
    }

    @Test("Nothing asks for camera access until the scanner requests it")
    func noRequestOnCreation() {
        permissions.cameraAuthorizationStatus = .notDetermined
        let viewModel = ScanningViewModel()

        #expect(permissions.requestCount == 0)
        #expect(viewModel.cameraAuthorizationStatus == .notDetermined)
    }

    /// The scanner reads the status through the view model, which holds the
    /// service in an @ObservationIgnored property. The status must still be
    /// tracked, or the camera never appears after the user taps Allow.
    @Test("Answering the prompt notifies whoever is observing the status")
    func statusChangeIsObserved() async {
        permissions.cameraAuthorizationStatus = .notDetermined
        permissions.answer = .authorized
        let viewModel = ScanningViewModel()
        let changed = Mutex(false)

        withObservationTracking {
            _ = viewModel.cameraAuthorizationStatus
        } onChange: {
            changed.withLock { $0 = true }
        }
        await viewModel.requestCameraAuthorization()

        #expect(changed.withLock { $0 })
    }
}

/// Answers the camera prompt with `answer` and counts how often it was asked.
/// Observable like PermissionService, so a status change reaches observers.
@MainActor
@Observable
final class FakePermissionService: PermissionServicing {
    var cameraAuthorizationStatus: AVAuthorizationStatus = .notDetermined
    var isScanningSupported = true
    @ObservationIgnored var answer: AVAuthorizationStatus = .authorized
    @ObservationIgnored private(set) var requestCount = 0

    func requestCameraAuthorization() async {
        requestCount += 1
        cameraAuthorizationStatus = answer
    }
}
