//
//  TitleDetailView.swift
//  Remaster
//
//  Created by Cameron Slash on 12/7/26.
//

import SwiftUI

struct TitleDetailView: View {
    @State private var viewModel: TitleDetailViewModel
    @State private var showDeleteConfirmation = false
    @State private var isTitleSearchPresented = false
    @State private var editingCopy: Copy?
    
    let onDelete: () -> Void
    let onTitleChange: (Title) -> Void
    
    var body: some View {
        Form {
            HStack(alignment: .bottom) {
                Poster(title: viewModel.title.tmdbId != nil ? viewModel.title.displayTitle : nil, posterURL: viewModel.title.posterURL, posterImage: viewModel.posterImage)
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
                    Text(viewModel.title.displayTitle)
                        .font(.title.bold())
                        .multilineTextAlignment(.leading)
                        .truncationMode(.tail)
                        .accessibilityIdentifier("page.titleDetail.title")
                    
                    Text(getSubtitleText())
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            
            if viewModel.title.tmdbId == nil {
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
                        .accessibilityIdentifier("page.titleDetail.findTitle")
                    }
                }
            }
            
            if viewModel.isTV, viewModel.titleSeasonScope != nil {
                Section {
                    LabeledContent("Seasons", value: viewModel.ownedSeasonsLabel)
                        .accessibilityIdentifier("page.titleDetail.seasonsOwned")
                    LabeledContent("Copies", value: "\(viewModel.copies.count)")
                        .accessibilityIdentifier("page.titleDetail.copiesOwned")
                } header: {
                    Text("Seasons you own")
                        .textCase(.uppercase)
                        .font(.footnote)
                } footer: {
                    if case .complete = viewModel.titleSeasonScope {
                        Text("\(viewModel.title.displayTitle) counts as owned in full\(viewModel.copies.count > 1 ? ", whatever other copies you have" : "").")
                            .accessibilityIdentifier("page.titleDetail.seasonsOwned.complete")
                    } else if let sharedSeasonsNote = viewModel.sharedSeasonsNote {
                        Text(sharedSeasonsNote)
                            .accessibilityIdentifier("page.titleDetail.seasonsOwned.footer")
                    }
                }
            }
            
            ForEach(viewModel.copies) { copy in
                Section {
                    CopySectionView(copy: copy)
                } header: {
                    HStack {
                        if viewModel.copies.count > 1, let displayTitle = copy.displayTitle {
                            if viewModel.isTV, let seasonScope = copy.getSeasonScope() {
                                Text(seasonScope.selectionText)
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                                    .textCase(.uppercase)
                                    .font(.footnote)
                            } else {
                                Text(displayTitle)
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                                    .textCase(.uppercase)
                                    .font(.footnote)
                            }
                        } else {
                            Text("Your Copy")
                                .textCase(.uppercase)
                                .font(.footnote)
                        }
                        
                        Spacer()
                        
                        Button("Edit") {
                            editingCopy = copy
                        }
                        .font(.subheadline)
                        .accessibilityIdentifier("page.titleDetail.copySection.edit")
                    }
                } footer: {
                    if let seasonOverlapNote = viewModel.getCopySeasonOverlapNote(copy) {
                        Text(seasonOverlapNote)
                            .accessibilityIdentifier("page.titleDetail.copySection.seasonOverlap")
                    }
                    
                    if let footerText = getSectionFooter(copy: copy) {
                        Text(footerText)
                            .accessibilityIdentifier("page.titleDetail.copySection.footer")
                    }
                }
            }
            
            Section {
                if viewModel.copies.count == 1 {
                    Button("Delete from Library", role: .destructive) {
                        showDeleteConfirmation = true
                    }
                    .accessibilityIdentifier("page.titleDetail.delete")
                }
            } footer: {
                Text("Your library is stored only on this iPhone")
            }
        }
        .toolbar {
            if viewModel.copies.count > 1 {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Picker("Sort By", selection: $viewModel.sortMode) {
                            ForEach(viewModel.sortModeOptions) { mode in
                                Text(mode.displayName)
                            }
                        }
                    } label: {
                        Image(systemName: "arrow.up.arrow.down")
                            .imageScale(.medium)
                    }
                    .accessibilityIdentifier("page.titleDetail.sort")
                }
            }
        }
        .sheet(item: $editingCopy) { copy in
            EditCopyView(copy) {
                editingCopy = nil
                onDelete()
            }
        }
        .confirmationDialog("Delete title?", isPresented: $showDeleteConfirmation, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                viewModel.deleteTitle(onComplete: {
                    onDelete()
                })
            }
            .accessibilityIdentifier("page.titleDetail.delete.confirm")
            
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("\(viewModel.title.displayTitle) along with ^[\(viewModel.copies.count) copy](inflect: true) will be removed from your library on this iPhone.")
        }
        .alert(error: $viewModel.error) {
            Button("OK") { }
        }
        .navigationDestination(isPresented: $isTitleSearchPresented) {
            if let copy = viewModel.copy {
                TitleSearchView(searchType: .titleNotConfirmed(
                    upc: copy.upc ?? copy.ean ?? "",
                    prefillQuery: viewModel.copyUPCTitle ?? ""
                )) { title in
                    viewModel.updateTitle(title) { newTitle in
                        onTitleChange(newTitle)
                    }
                    isTitleSearchPresented = false
                }
            }
        }
        .task {
            viewModel.fetchPoster()
            await viewModel.observeLibraryChanges()
        }
        .task(id: viewModel.title.posterUpdatedAt) {
            viewModel.fetchPoster()
        }
    }
    
    init(title: Title, onDelete: @escaping () -> Void, onTitleChange: @escaping (Title) -> Void) {
        self.viewModel = TitleDetailViewModel(title: title)
        self.onDelete = onDelete
        self.onTitleChange = onTitleChange
    }
    
    func getSubtitleText() -> String {
        var entries: [String] = []
        
        if let kind = viewModel.kind {
            entries.append(kind.displayName)
        }
        
        if let year = viewModel.title.year {
            entries.append(year.formatted(.number.grouping(.never)))
        }
        
        if viewModel.isTV {
            if let ownedSeasons = viewModel.ownedSeasons {
                entries.append(String(AttributedString(localized: "^[\(ownedSeasons.count) season](inflect: true)").characters))
            }
        }
        
        if viewModel.copies.count > 1 {
            entries.append(String(AttributedString(localized: "^[\(viewModel.copies.count) copy](inflect: true)").characters))
        } else {
            if let distributor = viewModel.distributor { entries.append(distributor) }
        }
        
        return entries.joined(separator: " · ")
    }
    
    private func getSectionFooter(copy: Copy) -> String? {
        let hasEditedFields = copy.wasFormatsEdited || copy.wasHDRFormatsEdited || copy.wasPackagingEdited
        
        if copy.wasAddedByTitleSearch, !copy.hasBarcode {
            if hasEditedFields {
                return "Added by title search, so there's no barcode. Everything here was entered by you."
            } else {
                return "Added by title search, so there's no barcode or edition details. Use Edit to fill in what you know."
            }
        } else if copy.wasAddedByTitleSearch, copy.hasBarcode {
            if hasEditedFields {
                return "We don't know this barcode's edition yet. Everything here was entered by you."
            } else {
                return "We don't know this barcode's edition yet, so there are no edition details. Use Edit to fill in what you know."
            }
        }
        
        return nil
    }
}

#Preview(arguments: [Title.rickAndMorty, Title.shrek]) { title in
    NavigationStack {
        Color.clear
            .navigationDestination(isPresented: .constant(true)) {
                TitleDetailView(title: title, onDelete: { }, onTitleChange: { _ in })
            }
    }
}
