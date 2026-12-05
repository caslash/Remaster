//
//  LibraryView.swift
//  Remaster
//
//  Created by Cameron Slash on 11/12/26.
//

import SwiftData
import SwiftUI

struct LibraryView: View {
    @Environment(\.horizontalSizeClass) private var hSizeClass
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openScanner) private var openScanner
    
    @AppStorage("formatFilter") var selectedFormatFilter: DiscFormat = .all
    
    @State private var viewModel: LibraryViewModel
    @State private var selection: LibraryItem? = nil
    @State private var isTitleSearchPresented = false
    @State private var selectedTitle: Title? = nil
    
    @Query(sort: \LibraryItem.dateAdded, order: .reverse) private var items: [LibraryItem]
    
    var filteredItems: [LibraryItem] {
        if selectedFormatFilter != .all {
            items.filter { item in
                if let ownedFormats = item.ownedFormats {
                    return ownedFormats.contains(selectedFormatFilter.rawValue)
                }
                return false
            }
        } else {
            items
        }
    }
    
    let onSuccess: (LibraryItem, SaveType) -> Void
    
    var body: some View {
        if hSizeClass == .regular {
            NavigationSplitView {
                libraryContent
                    .navigationTitle("Library")
                    .navigationSubtitle(!items.isEmpty ? "^[\(filteredItems.count) title](inflect: true)" : "")
                    .alert(error: self.$viewModel.error) {
                        Button("OK") { }
                    }
                    .safeAreaBar(edge: .top, spacing: 0) {
                        if !items.isEmpty {
                            Picker("Filter by format", selection: $selectedFormatFilter) {
                                ForEach(DiscFormat.allFilterCases) { format in
                                    Text(format.rawValue)
                                        .tag(format)
                                }
                            }
                            .pickerStyle(.segmented)
                            .padding(.horizontal)
                            .padding(.bottom)
                            .accessibilityIdentifier("page.library.filter")
                        }
                    }
                    .toolbar {
                        ToolbarItem(placement: .primaryAction) {
                            Menu {
                                Button {
                                    self.openScanner()
                                } label: {
                                    Label("Scan a Shelf", systemImage: "barcode.viewfinder")
                                }
                                
                                Button {
                                    isTitleSearchPresented = true
                                } label: {
                                    Label("Search by Title", systemImage: "magnifyingglass")
                                }
                            } label: {
                                Image(systemName: "plus")
                            }
                        }
                    }
                    .sheet(isPresented: $isTitleSearchPresented) {
                        NavigationStack {
                            TitleSearchView(searchType: .addTitle(upc: nil)) { title in
                                selectedTitle = title
                            }
                            .navigationDestination(item: $selectedTitle) { title in
                                ConfirmTitleSearchView(title: title) { item, saveType in
                                    isTitleSearchPresented = false
                                    onSuccess(item, saveType)
                                }
                            }
                            .toolbar {
                                ToolbarCloseButton(accessibilityIdentifier: "page.titleSearch.dismiss", closeAction: { isTitleSearchPresented = false })
                            }
                        }
                    }
            } detail: {
                if let selection {
                    NavigationStack {
                        LibraryItemDetailView(item: selection) {
                            self.selection = nil
                        }
                    }
                    .id(selection.persistentModelID)
                } else {
                    ContentUnavailableView("Select an Item", systemImage: "opticaldisc")
                }
            }
        } else {
            NavigationStack {
                libraryContent
                    .background(Color(.secondarySystemBackground))
                    .navigationTitle("Library")
                    .navigationSubtitle(!items.isEmpty ? "^[\(filteredItems.count) title](inflect: true)" : "")
                    .navigationDestination(item: $selection) { item in
                        LibraryItemDetailView(item: item) {
                            self.selection = nil
                        }
                    }
                    .safeAreaBar(edge: .top, spacing: 0) {
                        if !items.isEmpty {
                            Picker("Filter by format", selection: $selectedFormatFilter) {
                                ForEach(DiscFormat.allFilterCases) { format in
                                    Text(format.rawValue)
                                        .tag(format)
                                }
                            }
                            .pickerStyle(.segmented)
                            .padding(.horizontal)
                            .padding(.bottom)
                            .accessibilityIdentifier("page.library.filter")
                        }
                    }
                    .alert(error: self.$viewModel.error) {
                        Button("OK") { }
                    }
                    .toolbar {
                        ToolbarItem(placement: .primaryAction) {
                            Menu {
                                Button {
                                    self.openScanner()
                                } label: {
                                    Label("Scan a Shelf", systemImage: "barcode.viewfinder")
                                }
                                
                                Button {
                                    isTitleSearchPresented = true
                                } label: {
                                    Label("Search by Title", systemImage: "magnifyingglass")
                                }
                            } label: {
                                Image(systemName: "plus")
                            }
                        }
                    }
                    .sheet(isPresented: $isTitleSearchPresented) {
                        NavigationStack {
                            TitleSearchView(searchType: .addTitle(upc: nil)) { title in
                                selectedTitle = title
                            }
                            .navigationDestination(item: $selectedTitle) { title in
                                ConfirmTitleSearchView(title: title) { item, saveType in
                                    isTitleSearchPresented = false
                                    onSuccess(item, saveType)
                                }
                            }
                            .toolbar {
                                ToolbarCloseButton(accessibilityIdentifier: "page.titleSearch.dismiss", closeAction: { isTitleSearchPresented = false })
                            }
                        }
                    }
            }
        }
    }
    
    init(onSuccess: @escaping (LibraryItem, SaveType) -> Void) {
        self.viewModel = LibraryViewModel()
        self.onSuccess = onSuccess
    }
    
    @ViewBuilder
    private var libraryContent: some View {
        if items.isEmpty {
            VStack(spacing: 18) {
                Image(systemName: "barcode.viewfinder")
                    .resizable()
                    .frame(width: 64, height: 64)
                    .foregroundStyle(.secondary)
                
                Text("Start your library")
                    .font(.title2.bold())
                
                Text("Scan the barcode on each case and we'll identify the release and tell you when a better version exists.")
                    .foregroundStyle(.secondary)
                    .font(.headline)
                    .multilineTextAlignment(.center)
                    .padding(.bottom)
                
                VStack(spacing: 12) {
                    Button {
                        self.openScanner()
                    } label: {
                        Label("Scan a Shelf", systemImage: "barcode.viewfinder")
                    }
                    .fontWeight(.heavy)
                    .buttonSizing(.flexible)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    
                    Button("Search by Title") {
                        isTitleSearchPresented = true
                    }
                    .fontWeight(.heavy)
                    .buttonSizing(.flexible)
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                }
                
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "lock")
                        .foregroundStyle(.blue)
                    
                    Text("No account needed. Your library is stored only on this iPhone")
                        .multilineTextAlignment(.leading)
                        .font(.footnote)
                }
                .padding()
                .background(Color(.systemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .padding(.top)
            }
            .padding(.horizontal, 40)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if filteredItems.isEmpty {
            VStack(spacing: 12) {
                Image(systemName: "opticaldisc")
                    .font(.largeTitle)
                    .foregroundStyle(.secondary)
                
                Text("No \(selectedFormatFilter.rawValue)s")
                    .font(.title3.bold())
                
                Text("Nothing in your library is on \(selectedFormatFilter.rawValue).")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                
                Button("Clear Filter") {
                    selectedFormatFilter = .all
                }
                .fontWeight(.bold)
                .buttonStyle(.bordered)
                .controlSize(.large)
                .accessibilityIdentifier("page.library.filterEmpty.clear")
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            LibraryGrid(items: filteredItems, selection: $selection, onDelete: self.viewModel.deleteItem)
        }
    }
    
    private struct LibraryGrid: View {
        let items: [LibraryItem]
        @Binding var selection: LibraryItem?
        var onDelete: (LibraryItem) -> Void
        
        
        var body: some View {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: LibraryCardView.POSTER_WIDTH), spacing: 16)], spacing: 16) {
                    ForEach(items, id: \.id) { item in
                        Button { self.selection = item } label: {
                            LibraryCardView(item: item)
                                .padding(4)
                                .background(RoundedRectangle(cornerRadius: 6).fill(Color(.secondarySystemBackground)))
                                .contentShape(RoundedRectangle(cornerRadius: 6))
                                .contextMenu {
                                    Button(role: .destructive) {
                                        withAnimation {
                                            self.onDelete(item)
                                            self.selection = nil
                                        }
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }
                                }
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("page.library.card")
                    }
                }
                .padding(.horizontal)
                .padding(.top)
            }
        }
    }
}

#Preview("Empty State") {
    LibraryView() { _,_ in }
}

#if DEBUG
#Preview(traits: .modifier(PreviewLibraryItems())) {
    LibraryView() { _,_ in }
}
#endif
