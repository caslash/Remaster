//
//  CameraNotAuthorizedView.swift
//  Remaster
//
//  Created by Cameron Slash on 12/3/26.
//

import AVFoundation
import SwiftUI

struct CameraNotAuthorizedView: View {
    @Environment(\.openURL) private var openURL
    let authorizationStatus: AVAuthorizationStatus
    
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "video.slash")
                .resizable()
                .frame(width: 40, height: 40)
            
            Text("Camera access is off")
                .font(.subheadline)
            
            Text("Turn on camera access in Settings to scan barcodes.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            
            if authorizationStatus == .denied {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        openURL(url)
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.secondarySystemBackground))
    }
}

#Preview("Denied") {
    CameraNotAuthorizedView(authorizationStatus: .denied)
        .clipShape(RoundedRectangle(cornerRadius: 28))
        .padding(.leading)
}

#Preview("Restricted") {
    CameraNotAuthorizedView(authorizationStatus: .restricted)
        .clipShape(RoundedRectangle(cornerRadius: 28))
        .padding(.leading)
}
