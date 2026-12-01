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
    @State private var newestLibraryItem: LibraryItem?
    @State private var newestLibraryItemType: SaveType

    var body: some View {
        TabView(selection: $selection) {
            Tab("Library", systemImage: "books.vertical", value: .library) {
                LibraryView() { item, saveType in
                    self.newestLibraryItem = item
                    self.newestLibraryItemType = saveType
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
            ScanningView() { item, saveType in
                isScannerPresented = false
                self.newestLibraryItem = item
                self.newestLibraryItemType = saveType
            }
            .environment(\.openScanner, OpenScannerAction(isPresented: $isScannerPresented))
            .environment(\.closeScanner, CloseScannerAction(isPresented: $isScannerPresented))
        }
        .popup(item: $newestLibraryItem) { item in
            AddedToLibraryView(libraryItem: item, saveType: newestLibraryItemType)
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
    
    init(libraryItem: LibraryItem? = nil) {
        self._newestLibraryItem = State(initialValue: libraryItem)
        self._newestLibraryItemType = State(initialValue: .new)
    }
}

#if DEBUG && canImport(Vision)
#Preview {
    @Previewable @State var edition: Edition?
    
    var item: LibraryItem? {
        return .init(upc: edition?.barcodes.upc, ean: edition?.barcodes.ean, kind: edition?.title?.kind.rawValue, tmdbId: edition?.title?.tmdbId, ownedFormats: edition?.discContents?.map { $0.format.rawValue }, edition: edition)
    }
    
    Group {
        if edition != nil {
            ContentView(libraryItem: item)
        } else {
            ProgressView("Loading preview data...")
        }
    }
    .task {
        edition = try? await SimulatedBarcodeService().fetchBarcode("043396648654", shape: .ean13)
    }
}
#endif
