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
    @State private var editingCopy: Copy?
    
    let onDelete: () -> Void
    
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
            
            ForEach(viewModel.copies) { copy in
                Section {
                    CopySectionView(copy: copy)
                } header: {
                    HStack {
                        if let displayTitle = copy.displayTitle {
                            Text(displayTitle)
                                .lineLimit(1)
                                .truncationMode(.tail)
                                .textCase(.uppercase)
                                .font(.footnote)
                        }
                        
                        Spacer()
                        
                        Button("Edit") {
                            editingCopy = copy
                        }
                        .font(.subheadline)
                    }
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
        .sheet(item: $editingCopy) { copy in
            Text(copy.displayTitle ?? "")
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
        .task {
            viewModel.fetchPoster()
            await viewModel.observeLibraryChanges()
        }
        .task(id: viewModel.title.posterUpdatedAt) {
            viewModel.fetchPoster()
        }
    }
    
    init(title: Title, onDelete: @escaping () -> Void) {
        self.viewModel = TitleDetailViewModel(title: title)
        self.onDelete = onDelete
    }
    
    func getSubtitleText() -> String {
        var entries: [String] = []
        
        if let kind = viewModel.kind {
            entries.append(kind.displayName)
        }
        
        if let year = viewModel.title.year {
            entries.append(year.formatted(.number.grouping(.never)))
        }
        
        if viewModel.copies.count > 0 {
            entries.append(String(AttributedString(localized: "^[\(viewModel.copies.count) copy](inflect: true)").characters))
        }
        
        return entries.joined(separator: " · ")
    }
}

#Preview {
    TitleDetailView(title: Title.shrek, onDelete: { })
}
