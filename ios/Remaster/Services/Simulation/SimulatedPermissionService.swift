//
//  SimulatedPermissionService.swift
//  Remaster
//
//  Created by Cameron Slash on 12/3/26.
//

import AVFoundation
import Foundation
import Observation

#if DEBUG
/// Stands in for the camera permission under SIMULATED_SERVICES.
///
/// Without SIMULATED_CAMERA in the launch environment, scanning is reported as
/// unsupported, so the scanner sheet shows manual entry (what the Simulator does
/// anyway). With SIMULATED_CAMERA set to notDetermined, denied or restricted,
/// scanning is reported as supported with that permission, so the camera
/// fallback states can be reached without a camera.
///
/// It never reports authorized: that would create a DataScannerViewController
/// where VisionKit doesn't support one. It never shows a system prompt either;
/// a notDetermined "prompt" is answered denied after a few seconds.
@Observable
final public class SimulatedPermissionService: PermissionServicing {
    private static let promptDuration: Duration = .seconds(3)

    var cameraAuthorizationStatus: AVAuthorizationStatus
    let isScanningSupported: Bool

    init() {
        switch ProcessInfo.processInfo.environment["SIMULATED_CAMERA"] {
        case "notDetermined":
            self.cameraAuthorizationStatus = .notDetermined
            self.isScanningSupported = true
        case "denied":
            self.cameraAuthorizationStatus = .denied
            self.isScanningSupported = true
        case "restricted":
            self.cameraAuthorizationStatus = .restricted
            self.isScanningSupported = true
        default:
            self.cameraAuthorizationStatus = .denied
            self.isScanningSupported = false
        }
    }

    func requestCameraAuthorization() async {
        guard isScanningSupported, cameraAuthorizationStatus == .notDetermined else { return }

        try? await Task.sleep(for: Self.promptDuration)
        self.cameraAuthorizationStatus = .denied
    }
}
#endif
