//
//  ContentView.swift
//  Remaster
//
//  Created by Cameron Slash on 9/24/26.
//

import SwiftUI
import PopupView

#if DEBUG && canImport(Vision)
import Vision
#endif

enum RemasterTab: String, Hashable {
    case library, upgrades, watchlist, settings
}

struct ContentView: View {
    @Environment(\.horizontalSizeClass) private var hSizeClass
    @State private var selection: RemasterTab = .library
    @State private var isScannerPresented = false
    @State private var newestCopy: Copy?
    @State private var newestCopySaveType: SaveType

    var body: some View {
        TabView(selection: $selection) {
            Tab("Library", systemImage: "books.vertical", value: .library) {
                LibraryView() { copy, saveType in
                    self.newestCopy = copy
                    self.newestCopySaveType = saveType
                }
            }
            .accessibilityIdentifier("tab.library")
            
            Tab("Upgrades", systemImage: "arrow.up.circle", value: .upgrades) {
                UpgradesView()
            }
            .badge(0)
            .accessibilityIdentifier("tab.upgrades")
            
            Tab("Watchlist", systemImage: "bell", value: .watchlist) {
                WatchlistView()
            }
            .accessibilityIdentifier("tab.watchlist")
            
            Tab("Settings", systemImage: "gear", value: .settings) {
                SettingsView()
            }
            .accessibilityIdentifier("tab.settings")
        }
        .environment(\.openScanner, OpenScannerAction(isPresented: $isScannerPresented))
        .environment(\.closeScanner, CloseScannerAction(isPresented: $isScannerPresented))
        .sheet(isPresented: $isScannerPresented) {
            ScanningView() { copy, saveType in
                isScannerPresented = false
                self.newestCopy = copy
                self.newestCopySaveType = saveType
            }
            .environment(\.openScanner, OpenScannerAction(isPresented: $isScannerPresented))
            .environment(\.closeScanner, CloseScannerAction(isPresented: $isScannerPresented))
        }
        .popup(item: $newestCopy) { copy in
            AddedToLibraryView(copy: copy, saveType: newestCopySaveType)
        } customize: {
            $0
                .becomesKeyWindow(false)
                .closeOnTapOutside(true)
                .allowTapThroughBG(true)
                .type(hSizeClass == .regular ? .floater() : .floater(verticalPadding: 36))
                .position(hSizeClass == .regular ? .bottom : .top)
                .animation(.spring)
        }
    }
    
    init(copy: Copy? = nil) {
        self._newestCopy = State(initialValue: copy)
        self._newestCopySaveType = State(initialValue: .new)
    }
}

#if DEBUG && canImport(Vision)
#Preview {
    @Previewable @State var edition: Edition?
    
    var copy: Copy? {
        return .init(upc: edition?.barcodes.upc, ean: edition?.barcodes.ean, kind: edition?.title?.kind.rawValue, tmdbId: edition?.title?.tmdbId, ownedFormats: edition?.discContents?.map { $0.format.rawValue }, edition: edition)
    }
    
    Group {
        if edition != nil {
            ContentView(copy: copy)
        } else {
            ProgressView("Loading preview data...")
        }
    }
    .task {
        edition = try? await SimulatedBarcodeService().fetchBarcode("043396648654", shape: .ean13)
    }
}
#endif
