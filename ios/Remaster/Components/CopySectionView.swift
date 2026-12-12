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
            LabeledContent("Formats", value: ownedFormats.map({ $0.rawValue }).joined(separator: " + "))
                .accessibilityIdentifier("page.titleDetail.copySection.formats")
        }
        
        if let formats = copy.effectiveFormats, formats.contains(.uhd) {
            if let hdrFormats = copy.effectiveHDRFormats, !hdrFormats.isEmpty {
                LabeledContent("HDR", value: hdrFormats.map({ $0.rawValue }).joined(separator: ", "))
                    .accessibilityIdentifier("page.titleDetail.copySection.hdrFormats")
            } else if copy.effectiveHDRFormats == nil {
                LabeledContent("HDR", value: "Unknown")
                    .accessibilityIdentifier("page.titleDetail.copySection.hdrFormats")
            } else {
                LabeledContent("HDR", value: "None (SDR)")
                    .accessibilityIdentifier("page.titleDetail.copySection.hdrFormats")
            }
        }
        
        LabeledContent("Edition", value: edition?.editionFlags.getText() ?? "Unknown")
            .accessibilityIdentifier("page.titleDetail.copySection.edition")
        
        LabeledContent("Packaging", value: copy.effectivePackaging?.getText() ?? "Unknown")
            .accessibilityIdentifier("page.titleDetail.copySection.packaging")
        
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
