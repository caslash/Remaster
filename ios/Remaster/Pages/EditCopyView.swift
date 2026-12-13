//
//  EditCopyView.swift
//  Remaster
//
//  Created by Cameron Slash on 12/8/26.
//

import MultiPicker
import SwiftUI

struct EditCopyView: View {
    @Environment(\.dismiss) private var dismiss
    
    let onDelete: () -> Void
    
    @State private var viewModel: EditCopyViewModel
    @State private var isDeletePresented = false
    
    private var deleteDialogTitle: String {
        return viewModel.copy.title?.copies.count == 1 ?
        "Delete \(viewModel.copy.title?.displayTitle ?? "this title")?" :
        "Delete this copy?"
    }
    
    private var copiesCount: Int { viewModel.copy.title?.copies.count ?? 1 }
    private var isLastCopy: Bool { copiesCount == 1 }
    
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading) {
                        if let displayTitle = viewModel.copy.displayTitle {
                            Text(displayTitle)
                                .font(.headline)
                                .accessibilityIdentifier("page.editCopy.title")
                        }
                        
                        Text(getSubtitleText())
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("page.editCopy.subtitle")
                    }
                }
                
                Section {
                    MultiPicker("Formats", selection: $viewModel.formats) {
                        ForEach(DiscFormat.allCases) { format in
                            Text(format.rawValue)
                                .mpTag(format)
                        }
                    }
                    
                    if viewModel.edition != nil, viewModel.changedFormats {
                        Button {
                            viewModel.clearFormats()
                        } label: {
                            Label("Clear My Edit", systemImage: "arrow.uturn.backward")
                        }
                        .accessibilityIdentifier("page.editCopy.formats.clear")
                    }
                } header: {
                    Text("Formats In The Case")
                        .textCase(.uppercase)
                        .font(.footnote)
                } footer: {
                    if viewModel.changedFormats {
                        getEditedSectionFooterView(
                            fromScanText: viewModel.copy.ownedFormats?.joined(separator: " + ") ?? "Unknown",
                            fromTitleSearchText: "You picked these when you added it."
                        )
                        .accessibilityIdentifier("page.editCopy.formats.footer")
                    } else if viewModel.edition == nil {
                        Text("\(Image(systemName: "pencil")) Entered by you. You picked these when you added it.")
                            .accessibilityIdentifier("page.editCopy.formats.footer")
                    } else {
                        Text("Pick every format in the case. A combo pack counts as both.")
                            .accessibilityIdentifier("page.editCopy.formats.footer")
                    }
                }
                .accessibilityIdentifier("page.editCopy.formats")
                
                if viewModel.formats.contains(.uhd) {
                    Section {
                        MultiPicker("HDR Formats", selection: $viewModel.hdrFormats.withUnknownAndNone()) {
                            Text("Unknown")
                                .mpTag(UnknownOr<HDRFormat>.unknown)
                            
                            Text("None (SDR)")
                                .mpTag(UnknownOr<HDRFormat>.none)
                            
                            ForEach(HDRFormat.allCases) { format in
                                Text(format.rawValue)
                                    .mpTag(UnknownOr<HDRFormat>.value(format))
                            }
                        }
                        
                        if viewModel.changedHDRFormats {
                            Button {
                                viewModel.clearHDRFormats()
                            } label: {
                                Label("Clear My Edit", systemImage: "arrow.uturn.backward")
                            }
                            .accessibilityIdentifier("page.editCopy.hdrFormats.clear")
                        }
                    } header: {
                        Text("HDR")
                            .textCase(.uppercase)
                            .font(.footnote)
                    } footer: {
                        if viewModel.changedHDRFormats {
                            getEditedSectionFooterView(
                                fromScanText: getHDRFromScanText(),
                                fromTitleSearchText: "There's no scanned value, so clearing it goes back to Unknown."
                            )
                            .accessibilityIdentifier("page.editCopy.hdrFormats.footer")
                        } else {
                            Text("Pick every HDR format on the disc, or Unknown if you’re not sure.")
                                .accessibilityIdentifier("page.editCopy.hdrFormats.footer")
                        }
                    }
                    .accessibilityIdentifier("page.editCopy.hdrFormats")
                }
                
                Section {
                    MultiPicker("Packaging", selection: $viewModel.packaging.withUnknownAndNone()) {
                        Text("Unknown")
                            .mpTag(UnknownOr<Packaging.Flag>.unknown)
                        
                        Text("Standard case")
                            .mpTag(UnknownOr<Packaging.Flag>.none)
                        
                        ForEach(Packaging.Flag.allCases) { flag in
                            Text(flag.title)
                                .mpTag(UnknownOr<Packaging.Flag>.value(flag))
                        }
                    }
                    
                    if viewModel.changedPackaging {
                        Button {
                            viewModel.clearPackaging()
                        } label: {
                            Label("Clear My Edit", systemImage: "arrow.uturn.backward")
                        }
                        .accessibilityIdentifier("page.editCopy.packaging.clear")
                    }
                } header: {
                    Text("Packaging")
                        .textCase(.uppercase)
                        .font(.footnote)
                } footer: {
                    if viewModel.changedPackaging {
                        getEditedSectionFooterView(
                            fromScanText: viewModel.edition?.packaging?.getText() ?? "Unknown",
                            fromTitleSearchText: "There's no scanned value, so clearing it goes back to Unknown."
                        )
                        .accessibilityIdentifier("page.editCopy.packaging.footer")
                    } else {
                        Text("Standard case means no steelbook, slipcover or memorabilia. Pick Unknown if you're not sure. Packaging can be an upgrade on its own.")
                            .accessibilityIdentifier("page.editCopy.packaging.footer")
                    }
                }
                .accessibilityIdentifier("page.editCopy.packaging")
                
                Section {
                    Button("Delete This Copy", role: .destructive) {
                        isDeletePresented = true
                    }
                    .padding()
                    .buttonSizing(.flexible)
                    .controlSize(.large)
                    .listRowInsets(EdgeInsets())
                    .accessibilityIdentifier("page.editCopy.delete")
                } footer: {
                    if isLastCopy {
                        Text("This is your only copy of this title. Your details are saved only on this iPhone and aren't shared.")
                    } else {
                        Text("Removes only this copy. Your details are saved only on this iPhone and aren't shared.")
                    }
                }
            }
            .navigationTitle("Edit Copy")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", systemImage: "checkmark") {
                        viewModel.saveCopy {
                            dismiss()
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(viewModel.formats.isEmpty)
                    .accessibilityIdentifier("page.editCopy.save")
                }
                
                ToolbarCloseButton(accessibilityIdentifier: "page.editCopy.dismiss", hasPrimaryAction: true, closeAction: { dismiss() })
            }
            .alert(error: $viewModel.error) {
                Button("OK") { }
            }
            .confirmationDialog(deleteDialogTitle, isPresented: $isDeletePresented, titleVisibility: .visible) {
                Button(isLastCopy ? "Delete" : "Delete Copy", role: .destructive) {
                    let isLastCopy = isLastCopy
                    
                    viewModel.deleteCopy() {
                        if isLastCopy {
                            onDelete()
                        } else {
                            dismiss()
                        }
                    }
                }
                .accessibilityIdentifier("page.editCopy.delete.confirm")
                
                Button("Cancel", role: .cancel) { }
                    .accessibilityIdentifier("page.editCopy.delete.cancel")
            } message: {
                if !isLastCopy {
                    Text("Your \(viewModel.copy.displayTitle ?? "") copy will be removed from this iPhone. \(viewModel.copy.title?.displayTitle ?? "This title") stays in your library with your other ^[\(copiesCount - 1) copy](inflect: true).")
                } else {
                    Text("This is your only copy, so \(viewModel.copy.title?.displayTitle ?? "this title") will be removed from your library on this iPhone.")
                }
            }
        }
    }
    
    init(_ copy: Copy, onDelete: @escaping () -> Void) {
        self.viewModel = EditCopyViewModel(copy)
        self.onDelete = onDelete
    }
    
    private func getSubtitleText() -> String {
        var entries: [String] = []
        
        if viewModel.copy.editionData == nil {
            entries.append("Added by title search")
        } else if viewModel.copy.title?.tmdbId == nil {
            entries.append("Title not confirmed")
        } else if let titleName = viewModel.copy.title?.displayTitle {
            entries.append(titleName)
        }
        
        if let barcode = viewModel.copy.upc {
            entries.append("UPC \(barcode)")
        } else if let barcode = viewModel.copy.ean {
            entries.append("EAN \(barcode)")
        } else {
            entries.append("no barcode")
        }
        
        return entries.joined(separator: " · ")
    }
    
    @ViewBuilder
    private func getEditedSectionFooterView(fromScanText: String, fromTitleSearchText: String) -> some View {
        let enteredByYouLabel = Text("\(Image(systemName: "pencil")) Entered by you.")
            .fontWeight(.semibold)
            .foregroundStyle(.primary)
        let text = viewModel.edition != nil ? Text("From the scan: \(fromScanText).") : Text(fromTitleSearchText)
        
        Text("\(enteredByYouLabel) \(text)")
    }
    
    private func getHDRFromScanText() -> String {
        if let fromScanHDR = viewModel.edition?.hdr {
            if !fromScanHDR.isEmpty {
                return fromScanHDR.map({ $0.rawValue }).joined(separator: ", ")
            } else {
                return "None (SDR)"
            }
        } else {
            return "Unknown"
        }
    }
}

#Preview {
    @Previewable @State var isPresented = true
    
    NavigationStack {
        TitleDetailView(title: Title(displayTitle: "Shrek", copies: [Copy.shrek, Copy.shrekBoxSet]), onDelete: {}, onTitleChange: { _ in })
    }
    .sheet(isPresented: $isPresented) {
        EditCopyView(Copy.shrek) { }
    }
}
