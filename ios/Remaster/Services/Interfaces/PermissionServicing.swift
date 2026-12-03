//
//  PermissionServicing.swift
//  Remaster
//
//  Created by Cameron Slash on 12/3/26.
//

import AVFoundation
import Foundation

protocol PermissionServicing {
    var cameraAuthorizationStatus: AVAuthorizationStatus { get }
    var isScanningSupported: Bool { get }
    
    func requestCameraAuthorization() async
}
