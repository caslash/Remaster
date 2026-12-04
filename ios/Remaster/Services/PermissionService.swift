//
//  PermissionService.swift
//  Remaster
//
//  Created by Cameron Slash on 12/2/26.
//

import AVFoundation
import Foundation
import Observation
import VisionKit

@Observable
public final class PermissionService: PermissionServicing {
    var cameraAuthorizationStatus: AVAuthorizationStatus
    var isScanningSupported: Bool
    
    init() {
        self.cameraAuthorizationStatus = AVCaptureDevice.authorizationStatus(for: .video)
        self.isScanningSupported = DataScannerViewController.isSupported
    }
    
    public func requestCameraAuthorization() async {
        await AVCaptureDevice.requestAccess(for: .video)
        self.cameraAuthorizationStatus = AVCaptureDevice.authorizationStatus(for: .video)
    }
}
