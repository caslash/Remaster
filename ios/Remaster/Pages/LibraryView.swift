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
    @State private var selection: Title? = nil
    @State private var isTitleSearchPresented = false
    @State private var showDeleteConfirmation = false
    @State private var titleToDelete: Title? = nil
    @State private var searchedTitle: TMDBTitle? = nil
    
    @Query(sort: \Title.updatedAt, order: .reverse) private var titles: [Title]
    
    var filteredTitles: [Title] {
        if selectedFormatFilter != .all {
            titles.filter { title in
                return title.copies.contains { copy in
                    if let ownedFormats = copy.ownedFormats {
                        return ownedFormats.contains(selectedFormatFilter.rawValue)
                    }
                    return false
                }
            }
        } else {
            titles
        }
    }
    
    let onSuccess: (Copy, SaveType) -> Void
    
    var body: some View {
        if hSizeClass == .regular {
            NavigationSplitView {
                libraryContent
                    .navigationTitle("Library")
                    .navigationSubtitle(!titles.isEmpty ? "^[\(filteredTitles.count) title](inflect: true)" : "")
                    .alert(error: self.$viewModel.error) {
                        Button("OK") { }
                    }
                    .safeAreaBar(edge: .top, spacing: 0) {
                        if !titles.isEmpty {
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
                                searchedTitle = title
                            }
                            .navigationDestination(item: $searchedTitle) { title in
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
                        TitleDetailView(title: selection) {
                            self.selection = nil
                        } onTitleChange: { newTitle in
                            self.selection = newTitle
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
                    .navigationSubtitle(!titles.isEmpty ? "^[\(filteredTitles.count) title](inflect: true)" : "")
                    .navigationDestination(item: $selection) { selection in
                        TitleDetailView(title: selection) {
                            self.selection = nil
                        } onTitleChange: { newTitle in
                            self.selection = newTitle
                        }
                        .id(selection.persistentModelID)
                    }
                    .safeAreaBar(edge: .top, spacing: 0) {
                        if !titles.isEmpty {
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
                                searchedTitle = title
                            }
                            .navigationDestination(item: $searchedTitle) { title in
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
        if titles.isEmpty {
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
        } else if filteredTitles.isEmpty {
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
            LibraryGrid(titles: filteredTitles, selection: $selection, showDeleteConfirmation: $showDeleteConfirmation, titleToDelete: $titleToDelete)
                .confirmationDialog("Delete title?", isPresented: $showDeleteConfirmation, titleVisibility: .visible) {
                    Button("Delete", role: .destructive) {
                        if let titleToDelete {
                            withAnimation {
                                viewModel.deleteTitle(titleToDelete)
                                if selection == titleToDelete {
                                    selection = nil
                                }
                            }
                        }
                    }
                    .accessibilityIdentifier("page.library.delete.confirm")
                    
                    Button("Cancel", role: .cancel) {
                        titleToDelete = nil
                    }
                } message: {
                    if let titleToDelete {
                        Text("\(titleToDelete.displayTitle) along with ^[\(titleToDelete.copies.count) copy](inflect: true) will be removed from your library on this iPhone.")
                    }
                }
        }
    }
    
    private struct LibraryGrid: View {
        let titles: [Title]
        @Binding var selection: Title?
        @Binding var showDeleteConfirmation: Bool
        @Binding var titleToDelete: Title?
        
        var body: some View {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: LibraryCardView.POSTER_WIDTH), spacing: 16)], spacing: 16) {
                    ForEach(titles, id: \.id) { title in
                        Button { self.selection = title } label: {
                            LibraryCardView(title: title)
                                .padding(4)
                                .background(RoundedRectangle(cornerRadius: 6).fill(Color(.secondarySystemBackground)))
                                .contentShape(RoundedRectangle(cornerRadius: 6))
                                .contextMenu {
                                    Button(role: .destructive) {
                                        titleToDelete = title
                                        showDeleteConfirmation = true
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
