//
//  LibraryItemDetailView.swift
//  Remaster
//
//  Created by Cameron Slash on 11/23/26.
//

import SwiftUI

#if DEBUG && canImport(Vision)
import Vision
#endif

struct LibraryItemDetailView: View {
    @State private var viewModel: LibraryItemDetailViewModel
    @State private var showDeleteConfirmation = false
    @State private var isTitleSearchPresented = false
    
    let onDelete: () -> Void
    
    var body: some View {
        Form {
            HStack(alignment: .bottom) {
                Poster(title: viewModel.libraryItem.tmdbId != nil ? viewModel.libraryItem.displayTitle : nil, posterURL: viewModel.libraryItem.posterURL, posterImage: viewModel.posterImage)
                    .frame(width: 76, height: 114)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .overlay(alignment: .bottomLeading) {
                        if let format = viewModel.highestFormat?.displayString {
                            Text(format)
                                .font(.caption2.weight(.heavy))
                                .padding(2)
                                .background(in: RoundedRectangle(cornerRadius: 4))
                                .backgroundStyle(.ultraThickMaterial)
                                .padding(4)
                        }
                    }
                
                VStack(alignment: .leading) {
                    if let displayTitle = viewModel.libraryItem.displayTitle {
                        Text(displayTitle)
                            .font(.title.bold())
                            .multilineTextAlignment(.leading)
                            .truncationMode(.tail)
                            .accessibilityIdentifier("page.libraryDetail.title")
                    }
                    
                    Text(getSubtitleText())
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            
            if viewModel.libraryItem.tmdbId == nil {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Title not confirmed", systemImage: "exclamationmark.triangle")
                            .font(.headline)
                            .foregroundStyle(.orange)
                        
                        Text("We couldn't tell which movie or show this disc is. Find it to get the poster and year, and so upgrades can be checked.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        
                        Button("Find This Title") {
                            isTitleSearchPresented = true
                        }
                        .fontWeight(.bold)
                        .buttonStyle(.bordered)
                        .controlSize(.large)
                        .accessibilityIdentifier("page.libraryDetail.findTitle")
                    }
                }
            }
            
            Section {
                if viewModel.kind == .tv, let seasons = viewModel.libraryItem.seasonNote {
                    LabeledContent("Seasons", value: seasons)
                        .accessibilityIdentifier("page.libraryDetail.seasons")
                }
                
                if let ownedFormats = viewModel.libraryItem.ownedFormats {
                    LabeledContent("Formats", value: ownedFormats.joined(separator: " + "))
                        .accessibilityIdentifier("page.libraryDetail.formats")
                }
                
                if let hdrFormats = viewModel.edition?.hdr {
                    LabeledContent("HDR", value: hdrFormats.map { $0.rawValue }.joined(separator: ", "))
                }
                
                if viewModel.wasAddedByTitleSearch {
                    LabeledContent("Edition", value: "Unknown")
                        .accessibilityIdentifier("page.libraryDetail.edition")
                } else if let editionText = viewModel.edition?.editionText {
                    LabeledContent("Edition", value: editionText)
                        .accessibilityIdentifier("page.libraryDetail.edition")
                }
                
                if viewModel.copies > 1 {
                    LabeledContent("Copies", value: viewModel.copies.formatted(.number))
                        .accessibilityIdentifier("page.libraryDetail.copies")
                }
                
                LabeledContent("Added", value: viewModel.libraryItem.dateAdded.formatted(.dateTime))
                
                if let upc = viewModel.libraryItem.upc ?? viewModel.libraryItem.ean {
                    LabeledContent("UPC", value: upc)
                        .accessibilityIdentifier("page.libraryDetail.upc")
                }
            } header: {
                Text("Your Copy")
                    .textCase(.uppercase)
                    .font(.footnote.weight(.regular))
            } footer: {
                if let _ = viewModel.barcode, viewModel.wasAddedByTitleSearch {
                    Text("We don't know this barcode's edition yet, so there are no edition details.")
                } else if viewModel.wasAddedByTitleSearch {
                    Text("Added by title search, so there's no barcode or edition details.")
                }
            }
            
            Section {
                Button("Delete from Library", role: .destructive) {
                    showDeleteConfirmation = true
                }
                .accessibilityIdentifier("page.libraryDetail.delete")
            } footer: {
                Text("Your library is stored only on this iPhone")
            }
        }
        .confirmationDialog("Delete item?", isPresented: $showDeleteConfirmation, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                viewModel.deleteItem(onComplete: {
                    onDelete()
                })
            }
            .accessibilityIdentifier("page.libraryDetail.delete.confirm")
            
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("\(viewModel.libraryItem.displayTitle ?? viewModel.edition?.upcTitle ?? "This title") will be removed from your library on this iPhone")
        }
        .alert(error: $viewModel.error) {
            Button("OK") { }
        }
        .navigationDestination(isPresented: $isTitleSearchPresented) {
            TitleSearchView(searchType: .titleNotConfirmed(upc: viewModel.libraryItem.upc ?? viewModel.libraryItem.ean ?? "", prefillQuery: viewModel.edition?.upcTitle ?? "")) { title in
                viewModel.updateEditionTitle(title)
                isTitleSearchPresented = false
            }
        }
        .task {
            viewModel.fetchPoster()
            await viewModel.observeLibraryChanges()
        }
        .task(id: viewModel.libraryItem.posterUpdatedAt) {
            viewModel.fetchPoster()
        }
    }
    
    init(item: LibraryItem, onDelete: @escaping () -> Void) {
        self.viewModel = LibraryItemDetailViewModel(libraryItem: item)
        self.onDelete = onDelete
    }
    
    private func getSubtitleText() -> String {
        var entries: [String] = []
        
        let itemKind = Kind(rawValue: viewModel.libraryItem.kind ?? "")
        
        if let kind = itemKind ?? viewModel.edition?.title?.kind ?? viewModel.edition?.kind { entries.append(kind.displayName) }
        if let year = viewModel.libraryItem.year ?? viewModel.edition?.title?.year ?? viewModel.edition?.year { entries.append(year.formatted(.number.grouping(.never))) }
        if let distributor = viewModel.edition?.distributor { entries.append(distributor) }
        
        return entries.joined(separator: " · ")
    }
}

#if DEBUG && canImport(Vision)
#Preview("Hoppers") {
    let edition: Edition = Edition.hoppers
    
    var item: LibraryItem {
        return .init(upc: edition.barcodes.upc, ean: edition.barcodes.ean, kind: edition.title?.kind.rawValue, tmdbId: edition.title?.tmdbId, ownedFormats: edition.discContents?.map { $0.format.rawValue }, edition: edition)
    }
    
    NavigationStack {
        LibraryItemDetailView(item: item) { }
    }
}
#endif

#if DEBUG && canImport(Vision)
#Preview("Grinch") {
    let edition: Edition = Edition.grinch
    
    var item: LibraryItem {
        return .init(upc: edition.barcodes.upc, ean: edition.barcodes.ean, kind: edition.title?.kind.rawValue, tmdbId: edition.title?.tmdbId, ownedFormats: edition.discContents?.map { $0.format.rawValue }, edition: edition)
    }
    
    NavigationStack {
        LibraryItemDetailView(item: item) { }
    }
}
#endif
