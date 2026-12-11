//
//  Edition.swift
//  Remaster
//
//  Created by Cameron Slash on 10/27/26.
//

import Foundation

public nonisolated struct Edition: Codable, Identifiable {
    public var id: String
    var barcodes: Barcodes
    var asin: String?
    var imdbId: String?
    var upcTitle: String
    var enrichedTitle: String?
    var kind: Kind?
    var year: Int?
    var format: DiscFormat?
    var discContents: [DiscContent]?
    var hdr: [HDRFormat]?
    var packaging: Packaging?
    var editionFlags: EditionFlags
    var masterResolution: Resolution?
    var releaseDate: String?
    var distributor: String?
    var country: String?
    var coverImageURL: URL?
    var runtime: Int?
    var audio: String?
    var subtitles: [String]?
    var hasDigital: Bool?
    var title: TMDBTitle?
    var unmatchedTitle: Bool
    
    var editionText: String? { getEditionText() }
    var packagingText: String? { getPackagingText() }
    
    private func getEditionText() -> String? {
        var entries: [String] = []
        
        if self.editionFlags.allFalse { return "Standard" }

        if self.editionFlags.collector == true { entries.append("Collector's") }
        if self.editionFlags.limited == true { entries.append("Limited") }
        if self.editionFlags.boxset == true { entries.append("Box set") }
        if self.editionFlags.special == true { entries.append("Special") }
        if self.editionFlags.anniversary == true { entries.append("Anniversary") }
            
        return !entries.isEmpty ? entries.joined(separator: ", ") : "Unknown"
    }
    
    private func getPackagingText() -> String? {
        var entries: [String] = []
        
        if let packaging {
            if packaging.allNil { return "Unknown" }
            if packaging.allFalse { return "Standard case" }
            
            if packaging.steelbook == true { entries.append("Steelbook") }
            if packaging.memorabilia == true { entries.append("Memorabilia") }
            if packaging.slipcover == true { entries.append("Slipcover") }
            
            return !entries.isEmpty ? entries.joined(separator: ", ") : "Unknown"
        }
        
        return "Unknown"
    }
}

nonisolated struct Barcodes: Codable {
    var upc: String?
    var ean: String?
}

nonisolated struct DiscContent: Codable {
    var format: DiscFormat
    var regionFree: Bool?
    var regions: [String]?
    
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.format = try container.decode(DiscFormat.self, forKey: .format)
        
        do {
            if let listOfRegions = try container.decodeIfPresent([String].self, forKey: .region) {
                self.regions = listOfRegions
                self.regionFree = false
            } else {
                self.regions = nil
                self.regionFree = nil
            }
        } catch {
            self.regionFree = (try container.decodeIfPresent(String.self, forKey: .region)) == "Region free" ? true : nil
            self.regions = nil
        }
    }
    
    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        
        try container.encode(self.format, forKey: .format)
        if regionFree ?? false {
            try container.encode("Region free", forKey: .region)
        } else {
            try container.encodeIfPresent(regions, forKey: .region)
        }
    }
    
    enum CodingKeys: CodingKey {
        case format, region
    }
}

public nonisolated struct Packaging: Codable, Equatable, Hashable, FlagToggleable {
    var steelbook: Bool?
    var slipcover: Bool?
    var memorabilia: Bool?
    
    public init() {}
    public init(steelbook: Bool? = nil, slipcover: Bool? = nil, memorabilia: Bool? = nil) {
        self.steelbook = steelbook
        self.slipcover = slipcover
        self.memorabilia = memorabilia
    }
}

nonisolated extension Packaging {
    public enum Flag: String, ToggleFlag {
        case steelbook, slipcover, memorabilia
        
        public var keyPath: WritableKeyPath<Packaging, Bool?> {
            switch self {
            case .steelbook: \.steelbook
            case .slipcover: \.slipcover
            case .memorabilia: \.memorabilia
            }
        }
        
        public var title: String {
            switch self {
            case .steelbook: "Steelbook"
            case .slipcover: "Slipcover"
            case .memorabilia: "Memorabilia or collector's box"
            }
        }
    }
}

nonisolated extension Packaging {
    var allNil: Bool {
        Mirror(reflecting: self).children.allSatisfy { ($0.value as? Bool) == nil }
    }
    
    var allFalse: Bool {
        Mirror(reflecting: self).children.allSatisfy { ($0.value as? Bool) == false }
    }
}

nonisolated struct EditionFlags: Codable {
    var limited: Bool?
    var collector: Bool?
    var special: Bool?
    var anniversary: Bool?
    var boxset: Bool?
}

nonisolated extension EditionFlags {
    var allFalse: Bool {
        Mirror(reflecting: self).children.allSatisfy { ($0.value as? Bool) == false }
    }
}

public nonisolated enum Kind: String, Codable {
    case movie = "movie", tv = "tv"
    
    var displayName: String {
        switch self {
        case .movie: return "Movie"
        case .tv: return "TV"
        }
    }
}

public nonisolated enum DiscFormat: String, Comparable, Codable, CaseIterable, Identifiable {
    public static func < (lhs: DiscFormat, rhs: DiscFormat) -> Bool {
        return lhs.upgradeOrder < rhs.upgradeOrder
    }
    
    public static func sortList(_ list: [DiscFormat.RawValue]) -> [DiscFormat.RawValue] {
        return list.sorted(by: { lhs, rhs in
            switch (DiscFormat(rawValue: lhs), DiscFormat(rawValue: rhs)) {
            case let (lFormat?, rFormat?):
                return lFormat > rFormat
            case (_?, nil):
                return true
            case (nil, _?):
                return false
            case (nil, nil):
                return false
            }
        })
    }
    
    public static var allCases: [DiscFormat] {
        return [.dvd, .bluray, .uhd]
    }
    
    public static var allFilterCases: [DiscFormat] {
        return [.all, .dvd, .bluray, .uhd]
    }
    
    case all = "All", dvd = "DVD", bluray = "Blu-ray", uhd = "4K UHD"
    
    public var id: Self { self }
    
    var displayString: String {
        switch self {
        case .all: return "All"
        case .dvd: return "DVD"
        case .bluray: return "BR"
        case .uhd: return "4K"
        }
    }
    
    var chipString: String {
        switch self {
        case .all: return "All"
        case .dvd: return "DVD"
        case .bluray: return "BD"
        case .uhd: return "4K"
        }
    }
    
    private var upgradeOrder: Int {
        switch self {
        case .all: return -1
        case .dvd: return 0
        case .bluray: return 1
        case .uhd: return 2
        }
    }
}

nonisolated public enum HDRFormat: String, Identifiable, CaseIterable, Comparable, Codable {
    public static func < (lhs: HDRFormat, rhs: HDRFormat) -> Bool {
        return lhs.upgradeOrder < rhs.upgradeOrder
    }
    
    case hdr10 = "HDR10", hdr10plus = "HDR10+", dolbyvision = "Dolby Vision"
    
    public var id: Self { self }
    
    private var upgradeOrder: Int {
        switch self {
        case .hdr10: return 0
        case .hdr10plus: return 1
        case .dolbyvision: return 2
        }
    }
}

nonisolated enum Resolution: String, Codable {
    case native = "native", upscaled = "upscaled"
    
    var displayName: String {
        switch self {
        case .native: return "Native 4K"
        case .upscaled: return "Upscaled 4K"
        }
    }
}
