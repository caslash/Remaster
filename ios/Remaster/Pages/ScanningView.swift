//
//  ScanningView.swift
//  Remaster
//
//  Created by Cameron Slash on 11/12/26.
//

import Observation
import SwiftUI
import Vision
import VisionKit

struct ScanningView: View {
    private static let resultFlashDuration: Duration = .milliseconds(550)
    @State private var viewModel: ScanningViewModel = .init()
    @State private var isManualLookup = false
    
    @State private var isManualEntryPresented = false
    @State private var isTitleSearchPresented = false
    
    @State private var isResultRevealed = false
    
    @State private var selectedTitle: Title? = nil
    
    let onSuccess: (LibraryItem, SaveType) -> Void
    
    private var scanFeedback: ScanFeedback {
        if viewModel.isFetching { return .processing }
        if viewModel.edition != nil { return .success }
        if viewModel.error != nil || viewModel.networkError != nil { return .failure }
        return .idle
    }
    
    var body: some View {
        NavigationStack {
            BarcodeScanner(
                symbologies: [.ean13, .upce],
                isPresented: viewModel.isIdle && !isManualEntryPresented && !isTitleSearchPresented,
                cameraAuthorizationStatus: viewModel.cameraAuthorizationStatus,
                isScanningSupported: viewModel.isScanningSupported,
                feedback: isManualLookup ? .idle : scanFeedback,
                onScanned: { barcode, symbology in
                    isManualLookup = false
                    viewModel.processBarcode(barcode, shape: symbology)
                },
                onSuccess: onSuccess
            ) {
                manualEntry
                    .onAppear { isManualEntryPresented = true }
                    .onDisappear(perform: manualEntryDismissed)
            }
            .alert(error: scanOnly(afterResultFlash($viewModel.error))) {
                Button("OK", role: .close) {  }
                    .accessibilityIdentifier("page.scanning.alert.ok")
            }
            .alert(error: scanOnly(afterResultFlash($viewModel.networkError))) { error in
                if case .notFound = error {
                    Button("Search by Title") {
                        isTitleSearchPresented = true
                    }
                    .keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("page.scanning.alert.searchByTitle")
                }
                
                if error.isRetryable {
                    Button("Retry") {
                        viewModel.retry()
                    }
                    .accessibilityIdentifier("page.scanning.alert.retry")
                }
                
                Button("OK", role: .close) { }
                    .accessibilityIdentifier("page.scanning.alert.ok")
            } message: { error in
                Text(error.recoverySuggestion ?? "")
                    .accessibilityIdentifier("page.scanning.alert.message")
            }
            .navigationDestination(isPresented: $isTitleSearchPresented) {
                TitleSearchView(searchType: .addTitle(upc: viewModel.previousBarcode)) { title in
                    selectedTitle = title
                }
                .navigationDestination(item: $selectedTitle) { title in
                    ConfirmTitleSearchView(title: title, barcode: viewModel.previousBarcode, shape: viewModel.previousShape) { item, saveType in
                        isTitleSearchPresented = false
                        onSuccess(item, saveType)
                    }
                }
            }
            .sheet(item: afterResultFlash($viewModel.edition)) { edition in
                ConfirmScanView(edition: edition, onSuccess: onSuccess)
            }
            .task(id: scanFeedback) {
                guard scanFeedback.isResult else {
                    isResultRevealed = false
                    return
                }
                
                if !isManualLookup {
                    do {
                        try await Task.sleep(for: Self.resultFlashDuration)
                    } catch {
                        return
                    }
                }
                
                isResultRevealed = true
            }
            .task {
                if viewModel.isScanningSupported {
                    await self.viewModel.requestCameraAuthorization()
                }
            }
        }
    }
    
    private var manualEntry: some View {
        ManualEntryView(
            isFetching: isManualLookup && viewModel.isFetching,
            error: isManualLookup ? (viewModel.networkError ?? viewModel.error) : nil,
            networkError: $viewModel.networkError, isTitleSearchPresented: $isTitleSearchPresented,
            onSuccess: onSuccess
        ) { barcode, symbology in
            isManualLookup = true
            viewModel.processBarcode(barcode, shape: symbology)
        }
    }
    
    private func scanOnly<Failure>(_ error: Binding<Failure?>) -> Binding<Failure?> {
        Binding(
            get: { isManualLookup ? nil : error.wrappedValue },
            set: { error.wrappedValue = $0 }
        )
    }
    
    private func afterResultFlash<Value>(_ value: Binding<Value?>) -> Binding<Value?> {
        Binding(
            get: { isResultRevealed ? value.wrappedValue : nil },
            set: { value.wrappedValue = $0 }
        )
    }
    
    private func manualEntryDismissed() {
        viewModel.networkError = nil
        viewModel.error = nil
        isManualLookup = false
        isManualEntryPresented = false
    }
}

#Preview {
    ScanningView() { _, _ in }
}
