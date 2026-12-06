//
//  CopyDetailView.swift
//  Remaster
//
//  Created by Cameron Slash on 11/23/26.
//

import SwiftUI

#if DEBUG && canImport(Vision)
import Vision
#endif

struct CopyDetailView: View {
    @State private var viewModel: CopyDetailViewModel
    @State private var showDeleteConfirmation = false
    @State private var isTitleSearchPresented = false
    
    let onDelete: () -> Void
    
    var body: some View {
        Form {
            HStack(alignment: .bottom) {
                Poster(title: viewModel.copy.tmdbId != nil ? viewModel.copy.displayTitle : nil, posterURL: viewModel.copy.posterURL, posterImage: viewModel.posterImage)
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
                    if let displayTitle = viewModel.copy.displayTitle {
                        Text(displayTitle)
                            .font(.title.bold())
                            .multilineTextAlignment(.leading)
                            .truncationMode(.tail)
                            .accessibilityIdentifier("page.copyDetail.title")
                    }
                    
                    Text(getSubtitleText())
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            
            if viewModel.copy.tmdbId == nil {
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
                        .accessibilityIdentifier("page.copyDetail.findTitle")
                    }
                }
            }
            
            Section {
                if viewModel.kind == .tv, let seasons = viewModel.copy.seasonNote {
                    LabeledContent("Seasons", value: seasons)
                        .accessibilityIdentifier("page.copyDetail.seasons")
                }
                
                if let ownedFormats = viewModel.copy.ownedFormats {
                    LabeledContent("Formats", value: ownedFormats.joined(separator: " + "))
                        .accessibilityIdentifier("page.copyDetail.formats")
                }
                
                if let hdrFormats = viewModel.edition?.hdr {
                    LabeledContent("HDR", value: hdrFormats.map { $0.rawValue }.joined(separator: ", "))
                }
                
                if viewModel.wasAddedByTitleSearch {
                    LabeledContent("Edition", value: "Unknown")
                        .accessibilityIdentifier("page.copyDetail.edition")
                } else if let editionText = viewModel.edition?.editionText {
                    LabeledContent("Edition", value: editionText)
                        .accessibilityIdentifier("page.copyDetail.edition")
                }
                
                if viewModel.copies > 1 {
                    LabeledContent("Copies", value: viewModel.copies.formatted(.number))
                        .accessibilityIdentifier("page.copyDetail.copies")
                }
                
                LabeledContent("Added", value: viewModel.copy.dateAdded.formatted(.dateTime))
                
                if let upc = viewModel.copy.upc ?? viewModel.copy.ean {
                    LabeledContent("UPC", value: upc)
                        .accessibilityIdentifier("page.copyDetail.upc")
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
                .accessibilityIdentifier("page.copyDetail.delete")
            } footer: {
                Text("Your library is stored only on this iPhone")
            }
        }
        .confirmationDialog("Delete copy?", isPresented: $showDeleteConfirmation, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                viewModel.deleteCopy(onComplete: {
                    onDelete()
                })
            }
            .accessibilityIdentifier("page.copyDetail.delete.confirm")
            
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("\(viewModel.copy.displayTitle ?? viewModel.edition?.upcTitle ?? "This title") will be removed from your library on this iPhone")
        }
        .alert(error: $viewModel.error) {
            Button("OK") { }
        }
        .navigationDestination(isPresented: $isTitleSearchPresented) {
            TitleSearchView(searchType: .titleNotConfirmed(upc: viewModel.copy.upc ?? viewModel.copy.ean ?? "", prefillQuery: viewModel.edition?.upcTitle ?? "")) { title in
                viewModel.updateEditionTitle(title)
                isTitleSearchPresented = false
            }
        }
        .task {
            viewModel.fetchPoster()
            await viewModel.observeLibraryChanges()
        }
        .task(id: viewModel.copy.posterUpdatedAt) {
            viewModel.fetchPoster()
        }
    }
    
    init(copy: Copy, onDelete: @escaping () -> Void) {
        self.viewModel = CopyDetailViewModel(copy: copy)
        self.onDelete = onDelete
    }
    
    private func getSubtitleText() -> String {
        var entries: [String] = []
        
        let copyKind = Kind(rawValue: viewModel.copy.kind ?? "")
        
        if let kind = copyKind ?? viewModel.edition?.title?.kind ?? viewModel.edition?.kind { entries.append(kind.displayName) }
        if let year = viewModel.copy.year ?? viewModel.edition?.title?.year ?? viewModel.edition?.year { entries.append(year.formatted(.number.grouping(.never))) }
        if let distributor = viewModel.edition?.distributor { entries.append(distributor) }
        
        return entries.joined(separator: " · ")
    }
}

#if DEBUG && canImport(Vision)
#Preview("Hoppers") {
    let edition: Edition = Edition.hoppers
    
    var copy: Copy {
        return .init(upc: edition.barcodes.upc, ean: edition.barcodes.ean, kind: edition.title?.kind.rawValue, tmdbId: edition.title?.tmdbId, ownedFormats: edition.discContents?.map { $0.format.rawValue }, edition: edition)
    }
    
    NavigationStack {
        CopyDetailView(copy: copy) { }
    }
}
#endif

#if DEBUG && canImport(Vision)
#Preview("Grinch") {
    let edition: Edition = Edition.grinch
    
    var copy: Copy {
        return .init(upc: edition.barcodes.upc, ean: edition.barcodes.ean, kind: edition.title?.kind.rawValue, tmdbId: edition.title?.tmdbId, ownedFormats: edition.discContents?.map { $0.format.rawValue }, edition: edition)
    }
    
    NavigationStack {
        CopyDetailView(copy: copy) { }
    }
}
#endif
