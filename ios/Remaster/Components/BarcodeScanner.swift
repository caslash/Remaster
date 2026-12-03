//
//  BarcodeScanner.swift
//  Remaster
//
//  Created by Cameron Slash on 9/24/26.
//

import AVFoundation
import SwiftUI
import OSLog
import Vision
import VisionKit

struct BarcodeScanner<ManualEntry: View>: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.closeScanner) private var closeScanner
    var symbologies: [VNBarcodeSymbology] = []
    let isPresented: Bool
    let cameraAuthorizationStatus: AVAuthorizationStatus
    let onScanned: (String, VNBarcodeSymbology?) -> Void
    @ViewBuilder let manualEntry: () -> ManualEntry
    
    @State private var selectedTitle: Title?
    let onSuccess: (LibraryItem, SaveType) -> Void
    
    @State private var flashlight = Flashlight()
    
    @State private var cameraUnavailable: Bool = false
    
    var cameraUnavailableReason: CameraUnavailableReason? {
        if cameraUnavailable { return .unavailable }
        
        switch cameraAuthorizationStatus {
        case .notDetermined: return .notDetermined
        case .restricted: return .restricted
        case .denied: return .denied
        case .authorized: return nil
        @unknown default: return nil
        }
    }

    init(
        symbologies: [VNBarcodeSymbology] = [],
        isPresented: Bool,
        cameraAuthorizationStatus: AVAuthorizationStatus,
        onScanned: @escaping (String, VNBarcodeSymbology?) -> Void,
        onSuccess: @escaping (LibraryItem, SaveType) -> Void,
        @ViewBuilder manualEntry: @escaping () -> ManualEntry
    ) {
        self.symbologies = symbologies
        self.isPresented = isPresented
        self.cameraAuthorizationStatus = cameraAuthorizationStatus
        self.onScanned = onScanned
        self.onSuccess = onSuccess
        self.manualEntry = manualEntry
    }

    var body: some View {
        if DataScannerViewController.isSupported {
            VStack {
                cameraView
                    .clipShape(RoundedRectangle(cornerRadius: 28))
                    .padding()
                
                VStack(spacing: 8) {
                    Text("Scan Barcode")
                        .font(.title.bold())
                    
                    if cameraAuthorizationStatus == .denied || cameraAuthorizationStatus == .restricted {
                        Text("Or type the barcode, or search by title.")
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("Point the camera at the barcode on the back of the case.")
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.secondary)
                    }
                    
                    Spacer()
                    
                    VStack(spacing: 10) {
                        NavigationLink {
                            manualEntry()
                        } label: {
                            Text("Enter Barcode Manually")
                                .frame(maxWidth: .infinity)
                                .accessibilityIdentifier("page.scanning.enterManually")
                        }
                        .fontWeight(.bold)
                        .buttonStyle(.bordered)
                        .buttonSizing(.flexible)
                        .controlSize(.large)
                        
                        if cameraAuthorizationStatus == .denied || cameraAuthorizationStatus == .restricted {
                            NavigationLink {
                                TitleSearchView(searchType: .addTitle(upc: nil)) { title in
                                    selectedTitle = title
                                }
                                .navigationDestination(item: $selectedTitle) { title in
                                    ConfirmTitleSearchView(title: title) { item, saveType in
                                        dismiss()
                                        onSuccess(item, saveType)
                                    }
                                }
                            } label: {
                                Text("Search by Title")
                            }
                            .padding()
                            .buttonSizing(.flexible)
                            .controlSize(.large)
                        }
                        
                        Text("The camera is used only to read the barcode. Only the barcode number is sent to look up the disc.")
                            .multilineTextAlignment(.center)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 28)
                .padding(.top, 26)
            }
            .toolbar {
                ToolbarCloseButton(accessibilityIdentifier: "page.scanning.dismiss", closeAction: closeScanner.callAsFunction)
            }
        } else {
            manualEntry()
        }
    }
    
    @ViewBuilder
    private var cameraView: some View {
        if let cameraUnavailableReason {
            CameraFallbackView(cameraUnavailableReason: cameraUnavailableReason, onTryAgain: clearUnavailable)
        } else {
            DataScannerRepresentable(canScan: isPresented, symbologies: symbologies, cameraUnavailable: $cameraUnavailable, onScanned: onScanned)
                .overlay(alignment: .bottomTrailing) {
                    Button("Toggle Flashlight", systemImage: flashlight.isOn ? "flashlight.on.fill" : "flashlight.off.fill") {
                        flashlight.toggle()
                    }
                    .labelStyle(.iconOnly)
                    .clipShape(Circle())
                    .padding()
                    .buttonStyle(.glass)
                    .controlSize(.large)
                    .sensoryFeedback(.impact(weight: .light), trigger: flashlight.isOn)
                    .disabled(cameraUnavailable)
                }
                .onDisappear(perform: { flashlight.turnOff() })
                .onChange(of: cameraUnavailable) { _, newValue in
                    if newValue { flashlight.turnOff() }
                }
        }
    }
    
    private func clearUnavailable() {
        cameraUnavailable = false
    }
}

private struct DataScannerRepresentable: UIViewControllerRepresentable {
    fileprivate static let logger = Logger(subsystem: Bundle.main.bundleIdentifier!, category: "BarcodeScanner")
    let canScan: Bool
    let symbologies: [VNBarcodeSymbology]
    let cameraUnavailable: Binding<Bool>
    let onScanned: (String, VNBarcodeSymbology?) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: symbologies)],
            qualityLevel: .balanced,
            recognizesMultipleItems: false,
            isHighFrameRateTrackingEnabled: false,
            isHighlightingEnabled: true
        )
        scanner.delegate = context.coordinator
        
        do {
            try scanner.startScanning()
        } catch {
            Self.logger.error("BarcodeScanner error: \(error)")
            
            DispatchQueue.main.async {
                cameraUnavailable.wrappedValue = true
            }
        }
        
        return scanner
    }

    func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {
        context.coordinator.onScanned = onScanned
        context.coordinator.isPaused = !canScan
    }

    static func dismantleUIViewController(_ scanner: DataScannerViewController, coordinator: Coordinator) {
        scanner.stopScanning()
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(cameraUnavailable: cameraUnavailable, onScanned: onScanned)
    }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        var onScanned: (String, VNBarcodeSymbology?) -> Void
        var isPaused = false
        let cameraUnavailable: Binding<Bool>
        private var handledIds = Set<RecognizedItem.ID>()

        init(cameraUnavailable: Binding<Bool>, onScanned: @escaping (String, VNBarcodeSymbology?) -> Void) {
            self.cameraUnavailable = cameraUnavailable
            self.onScanned = onScanned
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            guard !isPaused else { return }
            for item in addedItems where !handledIds.contains(item.id) {
                guard case .barcode(let barcode) = item, let payload = barcode.payloadStringValue else {
                    continue
                }
                
                handledIds.insert(item.id)
                isPaused = true
                onScanned(payload, barcode.observation.symbology)
                return
            }
        }
        
        func dataScanner(_ dataScanner: DataScannerViewController, becameUnavailableWithError error: DataScannerViewController.ScanningUnavailable) {
            cameraUnavailable.wrappedValue = true
            DataScannerRepresentable.logger.error("BarcodeScanner error: \(error)")
        }
        
        func dataScanner(_ dataScanner: DataScannerViewController, didRemove removedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            removedItems.forEach { handledIds.remove($0.id) }
        }
    }
}

#Preview {
    NavigationStack {
        BarcodeScanner(isPresented: true, cameraAuthorizationStatus: .denied, onScanned: { _,_ in }, onSuccess: { _,_ in }) {
            ManualEntryView(onSubmit: { _,_ in })
        }
    }
}
