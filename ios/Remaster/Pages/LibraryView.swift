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
    @State private var selection: Copy? = nil
    @State private var isTitleSearchPresented = false
    @State private var selectedTitle: TMDBTitle? = nil
    
    @Query(sort: \Copy.dateAdded, order: .reverse) private var copies: [Copy]
    
    var filteredCopies: [Copy] {
        if selectedFormatFilter != .all {
            copies.filter { copy in
                if let ownedFormats = copy.ownedFormats {
                    return ownedFormats.contains(selectedFormatFilter.rawValue)
                }
                return false
            }
        } else {
            copies
        }
    }
    
    let onSuccess: (Copy, SaveType) -> Void
    
    var body: some View {
        if hSizeClass == .regular {
            NavigationSplitView {
                libraryContent
                    .navigationTitle("Library")
                    .navigationSubtitle(!copies.isEmpty ? "^[\(filteredCopies.count) title](inflect: true)" : "")
                    .alert(error: self.$viewModel.error) {
                        Button("OK") { }
                    }
                    .safeAreaBar(edge: .top, spacing: 0) {
                        if !copies.isEmpty {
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
                                ConfirmTitleSearchView(title: title) { copy, saveType in
                                    isTitleSearchPresented = false
                                    onSuccess(copy, saveType)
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
                        CopyDetailView(copy: selection) {
                            self.selection = nil
                        }
                    }
                    .id(selection.persistentModelID)
                } else {
                    ContentUnavailableView("Select a Copy", systemImage: "opticaldisc")
                }
            }
        } else {
            NavigationStack {
                libraryContent
                    .background(Color(.secondarySystemBackground))
                    .navigationTitle("Library")
                    .navigationSubtitle(!copies.isEmpty ? "^[\(filteredCopies.count) title](inflect: true)" : "")
                    .navigationDestination(item: $selection) { copy in
                        CopyDetailView(copy: copy) {
                            self.selection = nil
                        }
                    }
                    .safeAreaBar(edge: .top, spacing: 0) {
                        if !copies.isEmpty {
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
                                ConfirmTitleSearchView(title: title) { copy, saveType in
                                    isTitleSearchPresented = false
                                    onSuccess(copy, saveType)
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
    
    init(onSuccess: @escaping (Copy, SaveType) -> Void) {
        self.viewModel = LibraryViewModel()
        self.onSuccess = onSuccess
    }
    
    @ViewBuilder
    private var libraryContent: some View {
        if copies.isEmpty {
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
        } else if filteredCopies.isEmpty {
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
            LibraryGrid(copies: filteredCopies, selection: $selection, onDelete: self.viewModel.deleteCopy)
        }
    }
    
    private struct LibraryGrid: View {
        let copies: [Copy]
        @Binding var selection: Copy?
        var onDelete: (Copy) -> Void
        
        
        var body: some View {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: LibraryCardView.POSTER_WIDTH), spacing: 16)], spacing: 16) {
                    ForEach(copies, id: \.id) { copy in
                        Button { self.selection = copy } label: {
                            LibraryCardView(copy: copy)
                                .padding(4)
                                .background(RoundedRectangle(cornerRadius: 6).fill(Color(.secondarySystemBackground)))
                                .contentShape(RoundedRectangle(cornerRadius: 6))
                                .contextMenu {
                                    Button(role: .destructive) {
                                        withAnimation {
                                            self.onDelete(copy)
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
#Preview(traits: .modifier(PreviewCopies())) {
    LibraryView() { _,_ in }
}
#endif
