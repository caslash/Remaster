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
    let isScanningSupported: Bool
    let feedback: ScanFeedback
    let onScanned: (String, VNBarcodeSymbology?) -> Void
    @ViewBuilder let manualEntry: () -> ManualEntry
    
    @State private var selectedTitle: Title?
    let onSuccess: (LibraryItem, SaveType) -> Void
    
    @State private var flashlight = Flashlight()
    @State private var resumeFlashlight = false
    @State private var isScannerRunning = false
    
    @State private var scannedQuad: Quad?
    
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
        isScanningSupported: Bool,
        feedback: ScanFeedback = .idle,
        onScanned: @escaping (String, VNBarcodeSymbology?) -> Void,
        onSuccess: @escaping (LibraryItem, SaveType) -> Void,
        @ViewBuilder manualEntry: @escaping () -> ManualEntry
    ) {
        self.symbologies = symbologies
        self.isPresented = isPresented
        self.cameraAuthorizationStatus = cameraAuthorizationStatus
        self.isScanningSupported = isScanningSupported
        self.feedback = feedback
        self.onScanned = onScanned
        self.onSuccess = onSuccess
        self.manualEntry = manualEntry
    }

    var body: some View {
        if isScanningSupported {
            VStack {
                cameraView
                    .clipShape(RoundedRectangle(cornerRadius: 28))
                    .padding()
                
                VStack(spacing: 8) {
                    Text("Scan Barcode")
                        .font(.title.bold())
                    
                    if let cameraUnavailableReason, cameraUnavailableReason != .notDetermined {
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
                        
                        if let cameraUnavailableReason, cameraUnavailableReason != .notDetermined {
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
                                    .accessibilityIdentifier("page.scanning.searchByTitle")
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
            DataScannerRepresentable(
                canScan: isPresented && feedback == .idle,
                symbologies: symbologies,
                cameraUnavailable: $cameraUnavailable,
                isScanning: $isScannerRunning,
                onScanned: { payload, symbology, quad in
                    scannedQuad = quad
                    onScanned(payload, symbology)
                })
                .overlay {
                    ScanHighlight(feedback: feedback, quad: scannedQuad)
                }
                .overlay(alignment: .bottomTrailing) {
                    Button("Toggle Flashlight", systemImage: flashlight.isOn ? "flashlight.on.fill" : "flashlight.off.fill") {
                        flashlight.toggle()
                    }
                    .labelStyle(.iconOnly)
                    .clipShape(Circle())
                    .padding()
                    .buttonStyle(.glass)
                    .controlSize(.large)
                    .disabled(feedback != .idle)
                    .sensoryFeedback(.impact(weight: .light), trigger: flashlight.isOn)
                }
                .sensoryFeedback(trigger: feedback) { _, newValue in
                    switch newValue {
                    case .success: .success
                    case .failure: .error
                    case .processing: .selection
                    case .idle: nil
                    }
                }
                .onChange(of: feedback, feedbackChanged)
                .task(id: isScannerRunning, restoreFlashlightIfNeeded)
                .onDisappear {
                    resumeFlashlight = false
                    flashlight.turnOff()
                }
        }
    }
    
    private func feedbackChanged(from oldValue: ScanFeedback, to newValue: ScanFeedback) {
        if oldValue == .idle, newValue != .idle {
            resumeFlashlight = flashlight.isOn
            flashlight.turnOff()
        } else if newValue == .idle {
            scannedQuad = nil
        }
    }

    private func restoreFlashlightIfNeeded() async {
        guard isScannerRunning, resumeFlashlight else { return }

        do {
            try await Task.sleep(for: .milliseconds(400))
        } catch {
            return
        }

        guard isScannerRunning, feedback == .idle, resumeFlashlight else { return }
        resumeFlashlight = false
        if !flashlight.isOn { flashlight.toggle() }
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
    let isScanning: Binding<Bool>
    let onScanned: (String, VNBarcodeSymbology?, Quad) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: symbologies)],
            qualityLevel: .balanced,
            recognizesMultipleItems: false,
            isHighFrameRateTrackingEnabled: false,
            isHighlightingEnabled: false
        )
        scanner.delegate = context.coordinator
        
        return scanner
    }

    func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {
        context.coordinator.onScanned = onScanned
        context.coordinator.isPaused = !canScan
        
        if canScan, !scanner.isScanning {
            do {
                try scanner.startScanning()
                context.coordinator.scanningResumed()
            } catch {
                Self.logger.error("BarcodeScanner error: \(error)")
                
                DispatchQueue.main.async {
                    cameraUnavailable.wrappedValue = true
                }
            }
        } else if !canScan, scanner.isScanning {
            scanner.stopScanning()
        }
        
        context.coordinator.reportScanning(scanner.isScanning)
    }

    static func dismantleUIViewController(_ scanner: DataScannerViewController, coordinator: Coordinator) {
        scanner.stopScanning()
        coordinator.reportScanning(false)
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(cameraUnavailable: cameraUnavailable, isScanning: isScanning, onScanned: onScanned)
    }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        private static let resumeGracePeriod: TimeInterval = 1.5

        var onScanned: (String, VNBarcodeSymbology?, Quad) -> Void
        var isPaused = false
        let cameraUnavailable: Binding<Bool>
        let isScanning: Binding<Bool>

        private var blockedPayload: String?
        private var blockedSeenSinceResume = false
        private var resumedAt = Date.distantPast

        init(
            cameraUnavailable: Binding<Bool>,
            isScanning: Binding<Bool>,
            onScanned: @escaping (String, VNBarcodeSymbology?, Quad) -> Void
        ) {
            self.cameraUnavailable = cameraUnavailable
            self.isScanning = isScanning
            self.onScanned = onScanned
        }

        func scanningResumed() {
            resumedAt = .now
            blockedSeenSinceResume = false
        }

        func reportScanning(_ running: Bool) {
            DispatchQueue.main.async { [isScanning] in
                if isScanning.wrappedValue != running {
                    isScanning.wrappedValue = running
                }
            }
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            guard !isPaused else { return }

            updateBlock(addedItems: addedItems, allItems: allItems)

            for case .barcode(let barcode) in addedItems {
                guard let payload = barcode.payloadStringValue, payload != blockedPayload else { continue }

                blockedPayload = payload
                blockedSeenSinceResume = true
                isPaused = true
                onScanned(payload, barcode.observation.symbology, Quad(barcode.bounds))
                return
            }
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didRemove removedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            guard !isPaused, let blockedPayload else { return }

            if !allItems.contains(where: { Self.payload(of: $0) == blockedPayload }) {
                self.blockedPayload = nil
            }
        }

        func dataScanner(_ dataScanner: DataScannerViewController, becameUnavailableWithError error: DataScannerViewController.ScanningUnavailable) {
            reportScanning(false)
            cameraUnavailable.wrappedValue = true
            DataScannerRepresentable.logger.error("BarcodeScanner error: \(error)")
        }
        
        private func updateBlock(addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            guard let blocked = blockedPayload, !blockedSeenSinceResume else { return }

            let withinGrace = Date.now.timeIntervalSince(resumedAt) < Self.resumeGracePeriod
            let addedIDs = Set(addedItems.map(\.id))
            let matches = allItems.filter { Self.payload(of: $0) == blocked }
            let carriedOver = matches.contains { !addedIDs.contains($0.id) }

            if !matches.isEmpty, withinGrace || carriedOver {
                blockedSeenSinceResume = true
            } else if !withinGrace {
                blockedPayload = nil
            }
        }

        private static func payload(of item: RecognizedItem) -> String? {
            guard case .barcode(let barcode) = item else { return nil }
            return barcode.payloadStringValue
        }
    }
}

#Preview {
    NavigationStack {
        BarcodeScanner(isPresented: true, cameraAuthorizationStatus: .denied, isScanningSupported: true, onScanned: { _,_ in }, onSuccess: { _,_ in }) {
            ManualEntryView(
                networkError: .constant(nil),
                isTitleSearchPresented: .constant(false),
                onSuccess: { _,_ in },
                onSubmit: { _,_ in }
            )
        }
    }
}
