//
//  PermissionService.swift
//  Remaster
//
//  Created by Cameron Slash on 12/2/26.
//

import AVFoundation
import Foundation
import Observation

@Observable
public final class PermissionService: PermissionServicing {
    var cameraAuthorizationStatus: AVAuthorizationStatus
    
    init() {
        self.cameraAuthorizationStatus = AVCaptureDevice.authorizationStatus(for: .video)
    }
    
    public func requestCameraAuthorization() async {
        await AVCaptureDevice.requestAccess(for: .video)
        self.cameraAuthorizationStatus = AVCaptureDevice.authorizationStatus(for: .video)
    }
}
