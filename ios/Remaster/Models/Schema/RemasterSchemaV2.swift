//
//  RemasterSchemaV2.swift
//  Remaster
//
//  Created by Cameron Slash on 12/6/26.
//

import Foundation
import OSLog
import SwiftData
import Vision

public enum RemasterSchemaV2: VersionedSchema {
    public static var versionIdentifier = Schema.Version(2, 0, 0)
    public static var models: [any PersistentModel.Type] { [Copy.self, Title.self] }
    
    @Model
    public final class Copy {
        private static let logger = Logger(subsystem: Bundle.main.bundleIdentifier!, category: "Copy")
        
        var upc: String?
        var ean: String?
        var kind: Kind.RawValue?
        var tmdbId: String?
        var ownedFormats: [DiscFormat.RawValue]?
        var editionData: Data?
        var dateAdded: Date
        var displayTitle: String?
        var posterURL: URL?
        var year: Int?
        var posterUpdatedAt: Date?
        var seasonNote: String?
        var title: Title?
        
        @Attribute(.externalStorage)
        var imageData: Data?
        
        public init(upc: String?, ean: String?, kind: Kind.RawValue?, tmdbId: String?, ownedFormats: [DiscFormat.RawValue]?, edition: Edition?, dateAdded: Date = Date.now, imageData: Data? = nil, posterUpdatedAt: Date? = nil) {
            let encoder = JSONEncoder()
            
            self.upc = upc
            self.ean = ean
            self.kind = kind
            self.tmdbId = tmdbId
            self.displayTitle = edition?.title?.name ?? edition?.upcTitle
            self.posterURL = edition?.title?.posterURL ?? edition?.coverImageURL
            self.year = edition?.title?.year ?? edition?.year
            self.dateAdded = dateAdded
            self.posterUpdatedAt = posterUpdatedAt
            self.imageData = imageData
            
            if let ownedFormats {
                self.ownedFormats = DiscFormat.sortList(ownedFormats.unique())
            }
            
            if let edition {
                do {
                    self.editionData = try encoder.encode(edition)
                } catch {
                    Self.logger.error("Failed to encode Copy's edition: \(error)")
                    assertionFailure("Failed to encode Copy's edition: \(error)")
                }
            }
        }
        
        public init(title: TMDBTitle, ownedFormats: [DiscFormat.RawValue]?, barcode: String? = nil, symbology: VNBarcodeSymbology? = nil, dateAdded: Date = Date.now, imageData: Data? = nil, posterUpdatedAt: Date? = nil, seasonNote: String? = nil) {
            if let barcode {
                if case .upce = symbology {
                    self.upc = barcode
                    self.ean = nil
                } else {
                    if barcode.count == 13 {
                        self.ean = barcode
                        self.upc = nil
                    } else {
                        self.upc = barcode
                        self.ean = nil
                    }
                }
            } else {
                self.upc = nil
                self.ean = nil
            }
            
            self.kind = title.kind.rawValue
            self.tmdbId = title.tmdbId
            self.editionData = nil
            self.dateAdded = dateAdded
            self.displayTitle = title.name
            self.posterURL = title.posterURL
            self.year = title.year
            self.posterUpdatedAt = posterUpdatedAt
            self.imageData = imageData
            self.seasonNote = seasonNote
            
            if let ownedFormats {
                self.ownedFormats = DiscFormat.sortList(ownedFormats.unique())
            }
        }
        
        public func getEdition() -> Edition? {
            guard let data = editionData else { return nil }
            
            let decoder = JSONDecoder()
            
            do {
                return try decoder.decode(Edition.self, from: data)
            } catch {
                Self.logger.error("Failed to decode saved Copy's edition: \(error)")
                return nil
            }
        }
    }
    
    @Model
    public final class Title {
        var displayTitle: String
        var year: Int?
        var posterURL: URL?
        var kind: Kind.RawValue?
        var tmdbId: String?
        
        @Relationship(deleteRule: .cascade, inverse: \Copy.title)
        var copies: [Copy] = []
        
        init(displayTitle: String, year: Int? = nil, posterURL: URL? = nil, kind: Kind.RawValue? = nil, tmdbId: String? = nil) {
            self.displayTitle = displayTitle
            self.year = year
            self.posterURL = posterURL
            self.kind = kind
            self.tmdbId = tmdbId
        }
    }
}

public typealias Copy = RemasterSchemaV2.Copy
public typealias Title = RemasterSchemaV2.Title
