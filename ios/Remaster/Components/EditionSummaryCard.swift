//
//  EditionSummaryCard.swift
//  Remaster
//
//  Created by Cameron Slash on 11/19/26.
//

import SwiftUI

#if DEBUG && canImport(Vision)
import Vision
#endif

struct EditionSummaryCard: View {
    let title: String
    let posterURL: URL?
    let posterImage: UIImage?
    let format: DiscFormat?
    let barcodes: Barcodes?
    let barcode: String?
    let kind: Kind?
    let year: Int?
    let distributor: String?
    
    let titleNotConfirmed: Bool
    let someDetailsMissing: Bool
    let editionUnknown: Bool
    
    var chipText: String? {
        if editionUnknown {
            return "Exact edition unknown"
        }
        
        if titleNotConfirmed {
            return "Title not confirmed"
        } else if someDetailsMissing {
            return "Some details missing"
        }
        
        return nil
    }

    var body: some View {
        HStack(spacing: 16) {
            Poster(posterURL: posterURL, posterImage: posterImage)
                .frame(width: 76, height: 114)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(alignment: .bottomLeading) {
                    if let format = format?.displayString {
                        Text(format)
                            .font(.caption2.weight(.heavy))
                            .padding(2)
                            .background(in: RoundedRectangle(cornerRadius: 4))
                            .backgroundStyle(.ultraThickMaterial)
                            .padding(4)
                    }
                }
            
            VStack(alignment: .leading) {
                Text(title)
                    .multilineTextAlignment(.leading)
                    .font(.title2.weight(.heavy))
                    .accessibilityIdentifier("page.confirm.title")
                
                Text(getSubtitleText())
                    .font(.caption.weight(.regular))
                    .foregroundStyle(.secondary)
                
                if let upc = barcode ?? barcodes?.upc ?? barcodes?.ean {
                    Text("UPC \(upc)")
                        .font(.caption.weight(.regular))
                        .foregroundStyle(.secondary)
                } else {
                    Text("No barcode")
                        .font(.caption.weight(.regular))
                        .foregroundStyle(.secondary)
                }
                
                if let chipText {
                    Text(chipText)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.orange)
                        .padding(4)
                        .background(in: RoundedRectangle(cornerRadius: 6))
                        .backgroundStyle(.orange.opacity(0.15))
                }
            }
        }
    }
    
    init(title: String, posterURL: URL? = nil, posterImage: UIImage? = nil, format: DiscFormat? = nil, barcodes: Barcodes? = nil, barcode: String? = nil, kind: Kind? = nil, year: Int? = nil, distributor: String? = nil, titleNotConfirmed: Bool = false, someDetailsMissing: Bool = false, editionUnknown: Bool = false) {
        self.title = title
        self.posterURL = posterURL
        self.posterImage = posterImage
        self.format = format
        self.barcodes = barcodes
        self.barcode = barcode
        self.kind = kind
        self.year = year
        self.distributor = distributor
        self.titleNotConfirmed = titleNotConfirmed
        self.someDetailsMissing = someDetailsMissing
        self.editionUnknown = editionUnknown
    }
    
    private func getSubtitleText() -> String {
        var entries: [String] = []
        
        if let kind { entries.append(kind.displayName) }
        if let year { entries.append(year.formatted(.number.grouping(.never))) }
        if let distributor { entries.append(distributor) }
        
        return entries.joined(separator: " · ")
    }
}

#if DEBUG && canImport(Vision)
#Preview {
    let edition = Edition.hoppers
    
    Form {
        EditionSummaryCard(title: edition.upcTitle,
                           posterURL: edition.title?.posterURL ?? edition.coverImageURL,
                           format: edition.format,
                           barcodes: edition.barcodes,
                           kind: edition.title?.kind ?? edition.kind,
                           year: edition.title?.year ?? edition.year,
                           distributor: edition.distributor)
    }
}
#endif
