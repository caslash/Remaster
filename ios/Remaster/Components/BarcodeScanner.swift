//
//  BarcodeScanner.swift
//  Remaster
//
//  Created by Cameron Slash on 9/24/26.
//

import AVFoundation
import SwiftUI
import Vision
import VisionKit

struct BarcodeScanner<ManualEntry: View>: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.closeScanner) private var closeScanner
    @Environment(\.cameraAuthorizationStatus) private var cameraAuthorizationStatus
    var symbologies: [VNBarcodeSymbology] = []
    let isPresented: Bool
    let onScanned: (String, VNBarcodeSymbology?) -> Void
    @ViewBuilder let manualEntry: () -> ManualEntry
    
    @State var selectedTitle: Title?
    let onSuccess: (LibraryItem, SaveType) -> Void
    
    @State private var flashlight = Flashlight()

    init(
        symbologies: [VNBarcodeSymbology] = [],
        isPresented: Bool,
        onScanned: @escaping (String, VNBarcodeSymbology?) -> Void,
        onSuccess: @escaping (LibraryItem, SaveType) -> Void,
        @ViewBuilder manualEntry: @escaping () -> ManualEntry
    ) {
        self.symbologies = symbologies
        self.isPresented = isPresented
        self.onScanned = onScanned
        self.onSuccess = onSuccess
        self.manualEntry = manualEntry
    }

    var body: some View {
        if DataScannerViewController.isSupported && DataScannerViewController.isAvailable {
            VStack {
                DataScannerRepresentable(canScan: isPresented, symbologies: symbologies, onScanned: onScanned)
                    .clipShape(RoundedRectangle(cornerRadius: 28))
                    .padding(.leading)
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
                    }
                    .onDisappear(perform: { flashlight.turnOff() })
                
                VStack(spacing: 8) {
                    Text("Scan Barcode")
                        .font(.title.bold())
                    
                    Text("Point the camera at the barcode on the back of the case.")
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.secondary)
                    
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
                        
                        if cameraAuthorizationStatus != .authorized {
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
}

private struct DataScannerRepresentable: UIViewControllerRepresentable {
    let canScan: Bool
    let symbologies: [VNBarcodeSymbology]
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
        try? scanner.startScanning()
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
        Coordinator(onScanned: onScanned)
    }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        var onScanned: (String, VNBarcodeSymbology?) -> Void
        var isPaused = false
        private var handledIds = Set<RecognizedItem.ID>()

        init(onScanned: @escaping (String, VNBarcodeSymbology?) -> Void) {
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
        
        func dataScanner(_ dataScanner: DataScannerViewController, didRemove removedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            removedItems.forEach { handledIds.remove($0.id) }
        }
    }
}

#Preview {
    NavigationStack {
        BarcodeScanner(isPresented: true, onScanned: { _,_ in }, onSuccess: { _,_ in }) {
            ManualEntryView(onSubmit: { _,_ in })
        }
    }
}
