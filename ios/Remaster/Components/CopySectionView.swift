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
    let seasons: SeasonScope?
    
    var body: some View {
        if copy.kind == "tv" {
            LabeledContent("Seasons", value: seasons?.selectionText ?? copy.seasonNote ?? "Unknown")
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
        self.seasons = copy.getSeasonScope()
    }
}

#Preview(arguments: [Copy.hoppers, Copy.rickAndMorty, Copy.wandaVision]) { copy in
    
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
