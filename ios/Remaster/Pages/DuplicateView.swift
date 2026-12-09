//
//  DuplicateView.swift
//  Remaster
//
//  Created by Cameron Slash on 12/5/26.
//

import SwiftUI

struct DuplicateView: View {
    @State private var viewModel: DuplicateViewModel
    private let isSaving: Bool
    private let onDismiss: () -> Void
    private let onAddCopy: () -> Void
    
    var body: some View {
        Form {
            if let edition = viewModel.edition {
                EditionSummaryCard(
                    title: edition.unmatchedTitle ? edition.title?.name ?? edition.upcTitle : edition.upcTitle,
                    posterImage: viewModel.posterImage,
                    format: edition.format,
                    barcodes: edition.barcodes,
                    kind: edition.title?.kind ?? edition.kind,
                    year: edition.title?.year ?? edition.year,
                    distributor: edition.distributor)
            }
            
            Section {
                HStack(spacing: 12) {
                    Image(systemName: "square.on.square")
                        .font(.callout)
                        .accessibilityHidden(true)
                    
                    VStack(alignment: .leading) {
                        Text("You own this edition")
                            .font(.headline)
                        
                        Text(!viewModel.copies.isEmpty ? "^[\(viewModel.copies.count) copy](inflect: true) with this barcode" : "")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("page.duplicate.count")
                    }
                }
                
                if let ownedFormats = viewModel.ownedFormats {
                    LabeledContent("Formats", value: ownedFormats.joined(separator: " + "))
                        .accessibilityIdentifier("page.duplicate.formats")
                }
                
                if let hdrFormats = viewModel.edition?.hdr {
                    LabeledContent("HDR", value: hdrFormats.map { $0.rawValue }.joined(separator: ", "))
                        .accessibilityIdentifier("page.duplicate.hdr")
                }
                
                if let editionText = viewModel.edition?.editionText {
                    LabeledContent("Edition", value: editionText)
                        .accessibilityIdentifier("page.duplicate.edition")
                }
                
                if let packagingText = viewModel.edition?.packagingText {
                    LabeledContent("Packaging", value: packagingText)
                        .accessibilityIdentifier("page.duplicate.packaging")
                }
                
                if let dateAdded = viewModel.dateAdded {
                    LabeledContent("Added", value: dateAdded.formatted(.dateTime))
                        .accessibilityIdentifier("page.duplicate.dateAdded")
                }
            } footer: {
                Text("This is the same disc as a copy you already have. Bought a second one? Add it as another copy.")
            }
        }
        .navigationTitle("Already in your library")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden()
        .toolbar {
            ToolbarCloseButton(accessibilityIdentifier: "page.duplicate.dismiss", closeAction: onDismiss)
        }
        .safeAreaBar(edge: .bottom) {
            VStack {
                Button("Add Another Copy", action: onAddCopy)
                    .fontWeight(.bold)
                    .buttonStyle(.borderedProminent)
                    .buttonSizing(.flexible)
                    .controlSize(.large)
                    .disabled(isSaving)
                    .accessibilityIdentifier("page.duplicate.addCopy")
                
                Button("Cancel") {
                    onDismiss()
                }
                .fontWeight(.bold)
                .buttonStyle(.bordered)
                .buttonSizing(.flexible)
                .controlSize(.large)
                .accessibilityIdentifier("page.duplicate.cancel")
            }
            .safeAreaPadding(.horizontal)
        }
        .task {
            viewModel.fetchPoster()
        }
    }
    
    init(barcode: String?, isSaving: Bool, onDismiss: @escaping () -> Void, onAddCopy: @escaping () -> Void) {
        self.viewModel = DuplicateViewModel(barcode: barcode)
        self.isSaving = isSaving
        self.onDismiss = onDismiss
        self.onAddCopy = onAddCopy
    }
}

#if DEBUG
#Preview(traits: .modifier(PreviewCopies())) {
    Color.clear
    .sheet(isPresented: .constant(true)) {
        NavigationStack {
            DuplicateView(barcode: "043396648654", isSaving: false, onDismiss: { }, onAddCopy: {  })
        }
    }
}
#endif
