//
//  CopySectionView.swift
//  Remaster
//
//  Created by Cameron Slash on 12/7/26.
//

import SwiftUI

struct CopySectionView: View {
    let copy: Copy
    let edition: Edition?
    
    var body: some View {
        if copy.kind == "tv", let seasons = copy.seasonNote {
            LabeledContent("Seasons", value: seasons)
                .accessibilityIdentifier("page.titleDetail.copySection.seasons")
        }
        
        if let ownedFormats = copy.effectiveFormats {
            LabeledContent {
                Text("\(ownedFormats.map({ $0.rawValue }).joined(separator: " + "))")
                    .accessibilityIdentifier("page.titleDetail.copySection.formats")
            } label: {
                VStack(alignment: .leading) {
                    Text("Formats")
                    
                    if copy.wasFormatsEdited || copy.wasAddedByTitleSearch {
                        Label("Entered by you", systemImage: "pencil")
                            .foregroundStyle(.secondary)
                            .accessibilityElement(children: .combine)
                            .accessibilityIdentifier("page.titleDetail.copySection.formats.enteredByYou")
                    }
                }
            }
        }
        
        if let formats = copy.effectiveFormats, formats.contains(.uhd) {
            LabeledContent {
                if let hdrFormats = copy.effectiveHDRFormats, !hdrFormats.isEmpty {
                    Text(hdrFormats.map({ $0.rawValue }).joined(separator: ", "))
                        .accessibilityIdentifier("page.titleDetail.copySection.hdrFormats")
                } else if copy.effectiveHDRFormats == nil {
                    Text("Unknown")
                        .accessibilityIdentifier("page.titleDetail.copySection.hdrFormats")
                } else {
                    Text("None (SDR)")
                        .accessibilityIdentifier("page.titleDetail.copySection.hdrFormats")
                }
            } label: {
                VStack(alignment: .leading) {
                    Text("HDR")
                    
                    if copy.wasHDRFormatsEdited {
                        Label("Entered by you", systemImage: "pencil")
                            .foregroundStyle(.secondary)
                            .accessibilityElement(children: .combine)
                            .accessibilityIdentifier("page.titleDetail.copySection.hdrFormats.enteredByYou")
                    }
                }
            }
        }
        
        LabeledContent("Edition", value: edition?.editionFlags.getText() ?? "Unknown")
            .accessibilityIdentifier("page.titleDetail.copySection.edition")

        LabeledContent {
            Text(copy.effectivePackaging?.getText() ?? "Unknown")
                .accessibilityIdentifier("page.titleDetail.copySection.packaging")
        } label: {
            VStack(alignment: .leading) {
                Text("Packaging")
                
                if copy.wasPackagingEdited {
                    Label("Entered by you", systemImage: "pencil")
                        .foregroundStyle(.secondary)
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("page.titleDetail.copySection.packaging.enteredByYou")
                }
            }
        }
        
        LabeledContent("Added", value: copy.dateAdded.formatted(.dateTime))
            .accessibilityIdentifier("page.titleDetail.copySection.dateAdded")
        
        if let upc = copy.upc ?? copy.ean {
            LabeledContent("UPC", value: upc)
                .accessibilityIdentifier("page.titleDetail.copySection.upc")
        }
    }
    
    init(copy: Copy) {
        self.copy = copy
        self.edition = copy.getEdition()
    }
}

#Preview {
    let edition: Edition = Edition.hoppers
    
    var copy: Copy {
        return .init(upc: edition.barcodes.upc, ean: edition.barcodes.ean, kind: edition.title?.kind.rawValue, tmdbId: edition.title?.tmdbId, ownedFormats: edition.discContents?.map { $0.format.rawValue }, edition: edition)
    }
    
    Form {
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
                
                Button("Edit") { }
            }
        }
    }
}
