//
//  ConfirmScanView.swift
//  Remaster
//
//  Created by Cameron Slash on 11/19/26.
//

import FactoryKit
import SwiftUI

struct ConfirmScanView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: ConfirmScanViewModel
    @State private var isTitleSearchPresented = false
    
    let onSuccess: (Copy, SaveType) -> Void
    var edition: Edition {
        viewModel.edition
    }

    var body: some View {
        NavigationStack {
            Form {
                EditionSummaryCard(title: edition.unmatchedTitle ? edition.title?.name ?? edition.upcTitle : edition.upcTitle,
                                   posterURL: edition.title?.posterURL ?? edition.coverImageURL,
                                   format: edition.format,
                                   barcodes: edition.barcodes,
                                   kind: edition.title?.kind ?? edition.kind,
                                   year: edition.title?.year ?? edition.year,
                                   distributor: edition.distributor,
                                   titleNotConfirmed: viewModel.titleNotConfirmed,
                                   someDetailsMissing: viewModel.someDetailsMissing)
                    .confirmationDialog(viewModel.libraryError?.errorDescription ?? "", isPresented: $viewModel.isDuplicate, titleVisibility: .visible, presenting: viewModel.libraryError) { error in
                        
                        if case .extraFormat(let formats) = error {
                            Button("Add \(formats.joined(separator: " + ")) to Your Copy") { viewModel.addFormatsToExistingCopy() }
                        }
                        
                        Button(error == .duplicate ? "Add Another Copy" : "Add as Another Copy") { viewModel.saveToLibrary(isRetry: true) }
                        Button("Cancel", role: .cancel) {}
                    } message: { error in
                        Text(error.recoverySuggestion ?? "")
                    }
                
                if let duplicates = viewModel.titleDuplicates, !duplicates.isEmpty {
                    Section {
                        HStack(spacing: 12) {
                            Image(systemName: "square.on.square")
                                .font(.callout)
                                .accessibilityHidden(true)
                            
                            VStack(alignment: .leading) {
                                Text("You own \(edition.title?.name ?? "this title") on another copy")
                                    .font(.subheadline.weight(.semibold))
                                    .accessibilityIdentifier("page.confirm.ownedOther.title")
                                
                                Text("\(!viewModel.titleDuplicateOwnedFormats.isEmpty ? "\(viewModel.titleDuplicateOwnedFormats.joined(separator: " + ")). " : "")This is a different edition, so it's added as another copy.")
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                                    .accessibilityIdentifier("page.confirm.ownedOther.formats")
                            }
                        }
                    }
                }
                
                Section {
                    Picker("Format You Own", selection: $viewModel.discFormat) {
                        ForEach(DiscFormat.allCases) { format in
                            Text(format.rawValue).tag(format)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                    .accessibilityIdentifier("page.confirm.format")
                } header: {
                    Text("Format you own")
                        .textCase(.uppercase)
                        .font(.footnote.weight(.regular))
                }
                
                if viewModel.isTV {
                    Section {
                        NavigationLink(destination: ChooseSeasonsView(
                            edition: viewModel.edition,
                            numberOfSeasons: viewModel.numberOfSeasons,
                            seasonType: $viewModel.seasonType,
                            seasonSelection: $viewModel.seasonSelection
                        )) {
                            HStack {
                                Text("Seasons")
                                
                                Spacer()
                                
                                Text(seasonSubtext)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                
                Section {
                    if let secondFormat = viewModel.secondFormatName, viewModel.selectedFormatIncludedAndHasLeftover {
                        Toggle(isOn: $viewModel.includesOtherFormats) {
                            Text("Also includes \(secondFormat)")
                            Text("Combo pack - you own both formats")
                        }
                    }
                    
                    LabeledContent("HDR", value: viewModel.hdrFormats)
                    
                    LabeledContent("Edition", value: edition.editionFlags.getText())
                    
                    LabeledContent("Packaging", value: edition.packaging?.getText() ?? "Unknown")
                } footer: {
                    Text("Details come from the barcode. You can change them later.")
                }
            }
            .navigationTitle("Is this right?")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(isPresented: $isTitleSearchPresented) {
                TitleSearchView(searchType: .titleNotConfirmed(upc: edition.barcodes.upc ?? edition.barcodes.ean ?? "", prefillQuery: edition.upcTitle)) { title in
                    viewModel.updateEditionTitle(title)
                    isTitleSearchPresented = false
                }
            }
            .navigationDestination(item: $viewModel.duplicateCopy) { copy in
                DuplicateView(barcode: copy.upc ?? copy.ean, isSaving: viewModel.isSaving, onDismiss: { dismiss() }) {
                    viewModel.saveToLibrary(isRetry: true)
                }
            }
            .safeAreaBar(edge: .bottom) {
                VStack {
                    primaryButton
                        .disabled(viewModel.discFormat == nil || viewModel.isSaving)
                        .padding()
                        .fontWeight(.heavy)
                        .buttonSizing(.flexible)
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .accessibilityIdentifier("page.confirm.add")
                    
                    if edition.title != nil {
                        Button("Not this title? Search instead") {
                            isTitleSearchPresented = true
                        }
                        .accessibilityIdentifier("page.confirm.notThis")
                    } else {
                        Button("Find This Title") {
                            isTitleSearchPresented = true
                        }
                        .accessibilityIdentifier("page.confirm.findTitle")
                    }
                }
                .safeAreaPadding(.horizontal)
            }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button(role: .close) {
                        dismiss()
                    }
                }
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
    }
    
    init(edition: Edition, onSuccess: @escaping (Copy, SaveType) -> Void) {
        self.viewModel = ConfirmScanViewModel(edition: edition)
        self.onSuccess = onSuccess
    }
    
    @ViewBuilder
    private var primaryButton: some View {
        if let duplicates = viewModel.titleDuplicates, !duplicates.isEmpty, !viewModel.hasBarcodeMatch {
            Button("Add as Another Copy") {
                viewModel.saveToLibrary(isRetry: true)
            }
        } else {
            Button("Add to Library") {
                viewModel.saveToLibrary()
            }
        }
    }
    
    private var seasonSubtext: String {
        if viewModel.seasonType == .specific {
            return viewModel.seasonSelection.count == 1 ?
                 "Season \(viewModel.seasonSelection.rangeLabel)" :
                    "Seasons \(viewModel.seasonSelection.rangeLabel)"
        } else if viewModel.seasonType == .complete {
            return "Complete series"
        }
        
        return "Choose"
    }
}

#if DEBUG
#Preview {
    let edition: Edition = Edition.rickAndMorty

    Container.shared.remasterService.preview { MockRemasterService() }
    ConfirmScanView(edition: edition) { _, _ in }
}
#endif

#if DEBUG
#Preview("Duplicate Title", traits: .modifier(PreviewCopies())) {
    let edition: Edition = Edition.hoppers
    
    ConfirmScanView(edition: edition) { _, _ in }
}

class MockRemasterService: RemasterServicing {
    func fetchRemaster(_ pathName: String, httpMethod: String, queryItems: [URLQueryItem]?) async throws(BackendError) -> Data {
        guard pathName.starts(with: "/titles/tv/") else { throw BackendError.invalidURL }
        guard let jsonURL = Bundle.main.url(forResource: "rickandmorty-details", withExtension: "json", subdirectory: "Titles.bundle") else {
            throw BackendError.invalidURL
        }
        
        do {
            return try Data(contentsOf: jsonURL)
        } catch {
            throw BackendError.invalidResponse
        }
    }
}
#endif
