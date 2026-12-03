//
//  Flashlight.swift
//  Remaster
//
//  Created by Cameron Slash on 12/2/26.
//

import AVFoundation
import OSLog

@Observable
final class Flashlight {
    private static let logger = Logger(subsystem: Bundle.main.bundleIdentifier!, category: "Flashlight")
    private(set) var isOn = false
    
    private var device: AVCaptureDevice? {
        AVCaptureDevice.DiscoverySession(
            deviceTypes: [
                .builtInTripleCamera,
                .builtInDualCamera,
                .builtInDualWideCamera,
                .builtInWideAngleCamera
            ],
            mediaType: .video,
            position: .back
        ).devices.first
    }
    
    var isAvailable: Bool {
        device?.hasTorch == true
    }
    
    func toggle() {
        guard let device, device.hasTorch else { return }
        
        do {
            try device.lockForConfiguration()
            defer { device.unlockForConfiguration() }
            
            if device.torchMode == .on {
                device.torchMode = .off
                isOn = false
            } else {
                try device.setTorchModeOn(level: AVCaptureDevice.maxAvailableTorchLevel)
                isOn = true
            }
        } catch {
            Self.logger.log("Flashlight error: \(error)")
        }
    }
    
    func turnOff() {
        guard let device, device.hasTorch, device.torchMode == .on else { return }
        try? device.lockForConfiguration()
        device.torchMode = .off
        device.unlockForConfiguration()
        isOn = false
    }
}
