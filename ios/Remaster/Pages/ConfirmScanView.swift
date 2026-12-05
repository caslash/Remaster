//
//  ConfirmScanView.swift
//  Remaster
//
//  Created by Cameron Slash on 11/19/26.
//

import SwiftUI

#if DEBUG && canImport(Vision)
import Vision
#endif

struct ConfirmScanView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: ConfirmScanViewModel
    @State private var isTitleSearchPresented = false
    
    let onSuccess: (LibraryItem, SaveType) -> Void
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
                
                Section {
                    if let secondFormat = viewModel.secondFormatName, viewModel.selectedFormatIncludedAndHasLeftover {
                        Toggle(isOn: $viewModel.includesOtherFormats) {
                            Text("Also includes \(secondFormat)")
                            Text("Combo pack - you own both formats")
                        }
                    }
                    
                    LabeledContent("HDR", value: viewModel.hdrFormats)
                    
                    if let editionText = edition.editionText {
                        LabeledContent("Edition", value: editionText)
                    }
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
            .navigationDestination(item: $viewModel.duplicateItem) { item in
                DuplicateView(barcode: item.upc ?? item.ean, isSaving: viewModel.isSaving, onDismiss: { dismiss() }) {
                    viewModel.saveToLibrary(isRetry: true)
                }
            }
            .safeAreaBar(edge: .bottom) {
                VStack {
                    Button("Add to Library") {
                        viewModel.saveToLibrary()
                    }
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
            .onChange(of: viewModel.savedItem) { _, savedItem in
                if let savedItem {
                    dismiss()
                    onSuccess(savedItem, .new)
                }
            }
            .onChange(of: viewModel.updatedItem) { _, updatedItem in
                if let updatedItem {
                    dismiss()
                    onSuccess(updatedItem, .update)
                }
            }
        }
    }
    
    init(edition: Edition, onSuccess: @escaping (LibraryItem, SaveType) -> Void) {
        self.viewModel = ConfirmScanViewModel(edition: edition)
        self.onSuccess = onSuccess
    }
}

#if DEBUG && canImport(Vision)
#Preview {
    let edition: Edition = Edition.hoppers
    
    ConfirmScanView(edition: edition) { _, _ in }
}
#endif
