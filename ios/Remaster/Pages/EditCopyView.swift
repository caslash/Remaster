//
//  EditCopyView.swift
//  Remaster
//
//  Created by Cameron Slash on 12/8/26.
//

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
                        }
                        
                        Text(getSubtitleText())
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                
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
                ToolbarCloseButton(accessibilityIdentifier: "page.editCopy.dismiss", closeAction: { dismiss() })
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
