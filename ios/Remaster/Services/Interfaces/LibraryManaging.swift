//
//  LibraryManaging.swift
//  Remaster
//
//  Created by Cameron Slash on 11/21/26.
//

protocol LibraryManaging {
    func addToLibrary(_ copy: Copy, forceDuplicate: Bool) async throws
    func updateTitle(_ copy: Copy, title: TMDBTitle) throws
    func findCopiesWithBarcode(_ barcode: String?) throws -> [Copy]?
    func findAmountOfCopiesWithBarcode(upc: String?, ean: String?) throws -> Int
    func findCopiesByTitle(kind: String?, tmdbId: String?) throws -> [Copy]?
    func findTitle(kind: Kind.RawValue?, tmdbId: String?) throws -> Title?
    func addFormatsToExistingCopy(_ copy: Copy) async throws -> Copy
    func deleteFromLibrary(_ copy: Copy) throws
    func deleteFromLibrary(_ title: Title) throws
    func save() throws
}
