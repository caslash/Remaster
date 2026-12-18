//
//  ConfirmTitleSearchView.swift
//  Remaster
//
//  Created by Cameron Slash on 11/29/26.
//

import SwiftUI
import MultiPicker
import Vision

struct ConfirmTitleSearchView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: ConfirmTitleSearchViewModel
    let onSuccess: (Copy, SaveType) -> Void
    
    var body: some View {
        Form {
            EditionSummaryCard(
                title: viewModel.title.name,
                posterURL: viewModel.title.posterURL,
                barcode: viewModel.barcode,
                kind: viewModel.title.kind,
                year: viewModel.title.year,
                editionUnknown: true
            )
            .confirmationDialog(viewModel.libraryError?.errorDescription ?? "", isPresented: $viewModel.isDuplicate, titleVisibility: .visible, presenting: viewModel.libraryError) { error in
                Button(error == .duplicate ? "Add Another Copy" : "Add as Another Copy") { viewModel.saveToLibrary(isRetry: true) }
                    .accessibilityIdentifier("page.confirmTitle.duplicate.addCopy")
                
                Button("Cancel", role: .cancel) {}
                    .accessibilityIdentifier("page.confirmTitle.duplicate.cancel")
            } message: { error in
                Text(error.recoverySuggestion ?? "")
            }
            
            Section {
                MultiPicker("Formats you own", selection: $viewModel.ownedFormats) {
                    ForEach(DiscFormat.allCases) { format in
                        Text(format.rawValue)
                            .mpTag(format)
                            .accessibilityIdentifier("page.confirmTitle.format.\(format)")
                    }
                }
            } header: {
                Text("Formats You Own")
                    .textCase(.uppercase)
                    .font(.footnote.weight(.regular))
            } footer: {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Pick every format in the case. A combo pack counts as both.")
                        .multilineTextAlignment(.leading)
                    
                    if let barcode = viewModel.barcode {
                        Text("We'll keep barcode \(barcode) with your copy, but we don't know its exact edition yet. Your copy is saved only on this iPhone.")
                            .multilineTextAlignment(.leading)
                    } else {
                        Text("There's no barcode, so the exact edition stays unknown. Your copy is saved only on this iPhone.")
                            .multilineTextAlignment(.leading)
                    }
                }
            }
            
            if viewModel.title.kind == .tv {
                Section {
                    NavigationLink(destination: ChooseSeasonsView(
                        numberOfSeasons: viewModel.numberOfSeasons,
                        upcTitle: nil,
                        titleName: viewModel.title.name,
                        isLoadingSeasons: viewModel.isLoadingSeasons,
                        parsedSeasonScope: nil,
                        seasonScope: $viewModel.seasonScope,
                        seasonSelection: $viewModel.seasonSelection
                    )) {
                        HStack {
                            Text("Seasons")
                            
                            Spacer()
                            
                            Text(viewModel.seasonScope?.selectionText ?? "Choose")
                                .foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityIdentifier("page.confirmTitle.season.link")
                } header: {
                    Text("What You Own")
                        .textCase(.uppercase)
                        .font(.footnote.weight(.regular))
                } footer: {
                    Text("Pick the seasons in the case, or Complete series.")
                }
            }
        }
        .navigationTitle("Your Copy")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaBar(edge: .bottom) {
            Button("Add to Library") {
                viewModel.saveToLibrary()
            }
            .disabled(viewModel.isAddDisabled)
            .fontWeight(.bold)
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .buttonSizing(.flexible)
            .safeAreaPadding(.horizontal)
            .accessibilityIdentifier("page.confirmTitle.add")
        }
        .alert(error: $viewModel.error) {
            Button("OK") { }
        }
        .onChange(of: viewModel.savedCopy) { _, savedCopy in
            if let savedCopy {
                dismiss()
                onSuccess(savedCopy, .new)
            }
        }
        .onChange(of: viewModel.updatedCopy) { _, updatedCopy in
            if let updatedCopy {
                dismiss()
                onSuccess(updatedCopy, .update)
            }
        }
        .task {
            self.viewModel.loadNumberOfSeasons()
        }
    }
    
    init(title: TMDBTitle, barcode: String? = nil, shape: VNBarcodeSymbology? = nil, onSuccess: @escaping (Copy, SaveType) -> Void) {
        self.viewModel = ConfirmTitleSearchViewModel(title: title, barcode: barcode, shape: shape)
        self.onSuccess = onSuccess
    }
}

#Preview(arguments: [Edition.hoppers, Edition.rickAndMorty, Edition.wandaVision]) { edition in
    if let title = edition.title {
        NavigationStack {
            ConfirmTitleSearchView(title: title) { _,_ in }
        }
    }
}
