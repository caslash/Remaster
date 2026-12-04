//
//  CameraFallbackView.swift
//  Remaster
//
//  Created by Cameron Slash on 12/3/26.
//

import AVFoundation
import SwiftUI

struct CameraFallbackView: View {
    @Environment(\.openURL) private var openURL
    let cameraUnavailableReason: CameraUnavailableReason
    let onTryAgain: () -> Void
    
    var body: some View {
        VStack(spacing: 10) {
            if cameraUnavailableReason != .notDetermined {
                Image(systemName: "video.slash")
                    .font(.title)
                    .accessibilityHidden(true)
                
                Text(getSubHeadlineText())
                    .font(.subheadline)
                    .accessibilityIdentifier("page.scanning.cameraFallback.title")

                if let ctaString = getCTAString() {
                    Text(ctaString)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.secondary)
                }
                
                if cameraUnavailableReason == .denied {
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            openURL(url)
                        }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                    .accessibilityIdentifier("page.scanning.openSettings")
                } else if cameraUnavailableReason == .unavailable {
                    Button("Try Again", action: onTryAgain)
                        .accessibilityIdentifier("page.scanning.tryAgain")
                        .buttonStyle(.bordered)
                        .controlSize(.large)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.secondarySystemBackground))
    }
    
    private func getSubHeadlineText() -> String {
        switch cameraUnavailableReason {
        case .denied: return "Camera access is off"
        case .restricted: return "Camera restricted on this device"
        default: return "Camera unavailable"
        }
    }
    
    private func getCTAString() -> String? {
        switch cameraUnavailableReason {
        case .unavailable: return "Another app may be using the camera."
        case .denied: return "Turn on camera access in Settings to scan barcodes."
        default: return nil
        }
    }
}

#Preview("Denied") {
    CameraFallbackView(cameraUnavailableReason: .denied, onTryAgain: {})
        .clipShape(RoundedRectangle(cornerRadius: 28))
        .padding()
}

#Preview("Restricted") {
    CameraFallbackView(cameraUnavailableReason: .restricted, onTryAgain: {})
        .clipShape(RoundedRectangle(cornerRadius: 28))
        .padding()
}

#Preview("Not Determined") {
    CameraFallbackView(cameraUnavailableReason: .notDetermined, onTryAgain: {})
        .clipShape(RoundedRectangle(cornerRadius: 28))
        .padding()
}

#Preview("Unavailable") {
    CameraFallbackView(cameraUnavailableReason: .unavailable, onTryAgain: {})
        .clipShape(RoundedRectangle(cornerRadius: 28))
        .padding()
}
