//
//  Editions+Mocks.swift
//  Remaster
//
//  Created by Cameron Slash on 11/24/26.
//

#if DEBUG || PROFILING
import Foundation

nonisolated extension Edition {
    static let hoppers = Edition(
        id: "0043396648654",
        barcodes: Barcodes(upc: "043396648654", ean: "0043396648654"),
        asin: "B0GZ8H6XWW",
        imdbId: "tt26443616",
        upcTitle: "Hoppers",
        enrichedTitle: "Hoppers",
        kind: .movie,
        year: 2026,
        format: .uhd,
        discContents: [
            DiscContent(format: .uhd, regionFree: true),
            DiscContent(format: .bluray, regionFree: false, regions: ["A"])
        ],
        hdr: [.dolbyvision, .hdr10],
        packaging: Packaging(steelbook: true),
        editionFlags: EditionFlags(),
        masterResolution: .native,
        country: "United States",
        coverImageURL: URL(string: "https://imagestorage.org/043396648654.jpg"),
        audio: "English: Dolby Atmos English: Dolby TrueHD 7.1 (48kHz, 24-bit) French (Canada): Dolby Digital Plus 7.1 Spanish: Dolby Digital Plus 7.1 Japanese: Dolby Digital Plus 7.1 ( more ) | Audio descriptive",
        subtitles: ["English SDH", "French", "Japanese", "Spanish"],
        title: TMDBTitle(
            tmdbId: "1327819",
            kind: .movie,
            name: "Hoppers",
            year: 2026,
            imdbId: "tt26443616",
            posterURL: URL(string: "https://image.tmdb.org/t/p/w500/xjtWQ2CL1mpmMNwuU5HeS4Iuwuu.jpg")
        ),
        unmatchedTitle: false
    )

    static let grinch = Edition(
        id: "0191329282809",
        barcodes: Barcodes(upc: "191329282809", ean: "0191329282809"),
        asin: "B0FMGHFVNZ",
        imdbId: "tt0170016",
        upcTitle: "Dr. Seuss' How the Grinch Stole Christmas",
        year: 2000,
        format: .uhd,
        packaging: Packaging(),
        editionFlags: EditionFlags(anniversary: true),
        coverImageURL: URL(string: "https://imagestorage.org/0191329282809.jpg"),
        unmatchedTitle: true
    )

    static let wandaVision = Edition(
        id: "0786936900378",
        barcodes: Barcodes(upc: "786936900378", ean: "0786936900378"),
        asin: "B0CG6J1JLT",
        imdbId: "tt9140560",
        upcTitle: "WandaVision: The Complete Series",
        enrichedTitle: "WandaVision",
        kind: .tv,
        year: 2021,
        format: .uhd,
        discContents: [
            DiscContent(format: .uhd, regionFree: true),
            DiscContent(format: .uhd, regionFree: true)
        ],
        hdr: [.hdr10],
        packaging: Packaging(steelbook: true, memorabilia: true),
        editionFlags: EditionFlags(limited: false, collector: true, special: false, anniversary: false, boxset: false),
        masterResolution: .native,
        releaseDate: "2023-11-28",
        distributor: "Disney / Buena Vista",
        country: "United States",
        coverImageURL: URL(string: "https://imagestorage.org/786936900378.jpg"),
        runtime: 321,
        audio: "English: Dolby Atmos English: Dolby TrueHD 7.1 (48kHz, 24-bit) French (Canada): Dolby Digital 5.1 Spanish: Dolby Digital 5.1 (640 kbps) | Audio descriptive",
        subtitles: ["English SDH", "French", "Spanish"],
        hasDigital: false,
        title: TMDBTitle(tmdbId: "85271", kind: .tv, name: "WandaVision", year: 2021, imdbId: "tt9140560", posterURL: nil),
        unmatchedTitle: false
    )

    static let shrekBoxSet = Edition(
        id: "0191329262931",
        barcodes: Barcodes(upc: "191329262931", ean: "0191329262931"),
        asin: "B0D1W3F2RV",
        upcTitle: "Shrek: 4-Movie Collection",
        year: 2001,
        format: .uhd,
        discContents: [
            DiscContent(format: .uhd, regionFree: true),
            DiscContent(format: .uhd, regionFree: true),
            DiscContent(format: .uhd, regionFree: true),
            DiscContent(format: .uhd, regionFree: true),
            DiscContent(format: .uhd, regionFree: true)
        ],
        hdr: [.hdr10],
        packaging: Packaging(),
        editionFlags: EditionFlags(boxset: true),
        masterResolution: .upscaled,
        releaseDate: "2024-06-11",
        distributor: "Universal Studios",
        country: "United States",
        coverImageURL: URL(string: "https://imagestorage.org/191329262931.jpg"),
        runtime: 368,
        audio: "English: Dolby Atmos English: DTS:X Spanish: DTS 5.1 French: DTS 5.1",
        subtitles: ["English SDH", "French", "Spanish"],
        unmatchedTitle: true
    )

    static let shrek = Edition(
        id: "0191329289488",
        barcodes: Barcodes(upc: "191329289488", ean: "0191329289488"),
        imdbId: "tt0126029",
        upcTitle: "Shrek - 25th Anniversary Edition",
        enrichedTitle: "Shrek",
        kind: .movie,
        year: 2001,
        format: .uhd,
        discContents: [
            DiscContent(format: .uhd, regionFree: true),
            DiscContent(format: .bluray, regionFree: false, regions: ["A"]),
            DiscContent(format: .bluray, regionFree: false, regions: ["A"])
        ],
        hdr: [.dolbyvision, .hdr10],
        packaging: Packaging(steelbook: false, slipcover: true),
        editionFlags: EditionFlags(anniversary: true, boxset: false),
        masterResolution: .upscaled,
        releaseDate: "2026-11-03",
        distributor: "Universal Studios",
        country: "United States",
        coverImageURL: URL(string: "https://gruv.com/cdn/shop/files/1000862227_1_1214.jpg?v=1789991539&width=900"),
        runtime: 90,
        audio: "English: Dolby Atmos English: Dolby TrueHD 7.1 (48kHz, 24-bit) Spanish: DTS 5.1 French (Canada): DTS 5.1",
        subtitles: ["English SDH", "French", "Spanish"],
        hasDigital: true,
        title: TMDBTitle(
            tmdbId: "808",
            kind: .movie,
            name: "Shrek",
            year: 2001,
            imdbId: "tt0126029",
            posterURL: URL(string: "https://image.tmdb.org/t/p/w500/zscUsmzDJFZjUY8f8BQqMSWlmNQ.jpg")
        ),
        unmatchedTitle: false
    )

    static let rickAndMorty = Edition(
        id: "0883929838790",
        barcodes: Barcodes(upc: "883929838790", ean: "0883929838790"),
        asin: "B0F8JVN93M",
        imdbId: "tt2861424",
        upcTitle: "Rick and Morty: Season 8",
        enrichedTitle: "Rick and Morty",
        kind: .tv,
        year: 2025,
        format: .bluray,
        hdr: [],
        packaging: Packaging(),
        editionFlags: EditionFlags(),
        distributor: "Cartoon Network",
        coverImageURL: URL(string: "https://imagestorage.org/883929838790.jpg"),
        runtime: 23,
        title: TMDBTitle(
            tmdbId: "60625",
            kind: .tv,
            name: "Rick and Morty",
            year: 2013,
            imdbId: "tt2861424",
            posterURL: URL(string: "https://image.tmdb.org/t/p/w500/owhkU6KRqdXoUQpjV8uyZGPtX58.jpg")
        ),
        unmatchedTitle: false
    )

    static let rickAndMortySeason7 = Edition(
        id: "0883929815852",
        barcodes: Barcodes(upc: "883929815852", ean: "0883929815852"),
        asin: "B0CL56GJRN",
        imdbId: "tt2861424",
        upcTitle: "Rick and Morty: Season 7",
        enrichedTitle: "Rick and Morty",
        kind: .tv,
        year: 2023,
        format: .dvd,
        hdr: [],
        packaging: Packaging(),
        editionFlags: EditionFlags(),
        country: "United States",
        coverImageURL: URL(string: "https://imagestorage.org/883929815852.jpg"),
        audio: "TBA",
        subtitles: ["None"],
        title: TMDBTitle(
            tmdbId: "60625",
            kind: .tv,
            name: "Rick and Morty",
            year: 2013,
            imdbId: "tt2861424",
            posterURL: URL(string: "https://image.tmdb.org/t/p/w500/owhkU6KRqdXoUQpjV8uyZGPtX58.jpg")
        ),
        unmatchedTitle: false
    )

    static let theOffice = Edition(
        id: "0191329289419",
        barcodes: Barcodes(upc: "191329289419", ean: "0191329289419"),
        asin: "B0GSWL2CT7",
        imdbId: "tt0386676",
        upcTitle: "The Office: The Complete Series - Superfan Extended Episodes",
        enrichedTitle: "The Office",
        kind: .tv,
        year: 2005,
        format: .bluray,
        discContents: Array(repeating: DiscContent(format: .bluray, regionFree: false, regions: ["A"]), count: 30),
        hdr: [],
        packaging: Packaging(slipcover: true),
        editionFlags: EditionFlags(),
        country: "United States",
        coverImageURL: URL(string: "https://imagestorage.org/191329289419.jpg"),
        audio: "English: DTS-HD Master Audio 5.1",
        subtitles: ["The Office: Season One English SDH The Office: Season Two English SDH 7 more titles ( more )"],
        title: TMDBTitle(
            tmdbId: "2316",
            kind: .tv,
            name: "The Office",
            year: 2005,
            imdbId: "tt0386676",
            posterURL: URL(string: "https://image.tmdb.org/t/p/w500/dg9e5fPRRId8PoBE0F6jl5y85Eu.jpg")
        ),
        unmatchedTitle: false
    )

    /// A TV edition whose UPC title doesn't name any seasons, so its copy has no season scope.
    static let arcane = Edition(
        id: "0000000000001",
        barcodes: Barcodes(upc: "000000000001", ean: "0000000000001"),
        imdbId: "tt11126994",
        upcTitle: "Arcane",
        enrichedTitle: "Arcane",
        kind: .tv,
        year: 2021,
        format: .bluray,
        hdr: [],
        packaging: Packaging(),
        editionFlags: EditionFlags(),
        title: TMDBTitle(
            tmdbId: "94605",
            kind: .tv,
            name: "Arcane",
            year: 2021,
            imdbId: "tt11126994"
        ),
        unmatchedTitle: false
    )
}

nonisolated extension DiscContent {
    init(format: DiscFormat, regionFree: Bool? = nil, regions: [String]? = nil) {
        self.format = format
        self.regionFree = regionFree
        self.regions = regions
    }
}
#endif
