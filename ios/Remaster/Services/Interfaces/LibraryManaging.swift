//
//  LibraryManaging.swift
//  Remaster
//
//  Created by Cameron Slash on 11/21/26.
//

protocol LibraryManaging {
    func addToLibrary(_ item: LibraryItem, forceDuplicate: Bool) async throws
    func updateTitle(_ item: LibraryItem, title: Title) throws
    func findCopiesWithBarcode(_ barcode: String?) throws -> [LibraryItem]?
    func findAmountOfCopiesWithBarcode(upc: String?, ean: String?) throws -> Int
    func findCopiesByTitle(kind: String?, tmdbId: String?) throws -> [LibraryItem]?
    func addFormatsToExistingCopy(_ item: LibraryItem) async throws -> LibraryItem
    func deleteFromLibrary(_ item: LibraryItem) throws
}
