//
//  LibraryService.swift
//  Remaster
//
//  Created by Cameron Slash on 11/21/26.
//

import FactoryKit
import Foundation
import OSLog
import SwiftData

@MainActor
public class LibraryService: LibraryManaging {
    private static let logger = Logger(subsystem: Bundle.main.bundleIdentifier!, category: "LibraryService")
    
    @Injected(\.modelContainer) private var modelContainer: ModelContainer
    @Injected(\.posterService) private var posterService: any PosterStore

    func addToLibrary(_ item: LibraryItem, forceDuplicate: Bool = false) async throws {
        do {
            try await self.checkForDuplicate(item: item, skipCheck: forceDuplicate)
            
            if item.ownedFormats != nil {
                item.ownedFormats = DiscFormat.sortList(item.ownedFormats!)
            }
            
            self.modelContainer.mainContext.insert(item)
            try self.modelContainer.mainContext.save()
        } catch {
            self.modelContainer.mainContext.rollback()
            throw error
        }
        
        self.savePoster(item: item)
    }
    
    func updateTitle(_ item: LibraryItem, title: Title) throws {
        do {
            if var itemEdition = item.getEdition() {
                itemEdition.title = title
                item.editionData = try JSONEncoder().encode(itemEdition)
            }
            
            item.posterURL = title.posterURL ?? item.posterURL
            item.displayTitle = title.name
            item.year = title.year ?? item.year
            item.kind = title.kind.rawValue
            item.tmdbId = title.tmdbId
            
            try self.modelContainer.mainContext.save()
        } catch {
            self.modelContainer.mainContext.rollback()
            throw error
        }
        
        self.savePoster(item: item)
    }

    func findCopiesWithBarcode(_ barcode: String?) throws -> [LibraryItem]? {
        guard let barcode else { return nil }
        let descriptor: FetchDescriptor<LibraryItem> = .init(predicate: #Predicate { $0.upc == barcode || $0.ean == barcode }, sortBy: [
            SortDescriptor(\.dateAdded, order: .reverse)
        ])
        let copies = try self.modelContainer.mainContext.fetch(descriptor)
        return copies.isEmpty ? nil : copies
    }
    
    func findAmountOfCopiesWithBarcode(upc: String?, ean: String?) throws -> Int {
        guard upc != nil || ean != nil else { return 0 }
        let descriptor: FetchDescriptor<LibraryItem> = .init(predicate: #Predicate {
            ($0.upc != nil && $0.upc == upc) || ($0.ean != nil && $0.ean == ean)
        })
        return try self.modelContainer.mainContext.fetchCount(descriptor)
    }

    func findCopiesByTitle(kind: String?, tmdbId: String?) throws -> [LibraryItem]? {
        guard let kind, let tmdbId else { return nil }
        let descriptor: FetchDescriptor<LibraryItem> = .init(predicate: #Predicate { $0.kind == kind && $0.tmdbId == tmdbId })
        let copies = try self.modelContainer.mainContext.fetch(descriptor)
        return copies.isEmpty ? nil : copies
    }
    
    func addFormatsToExistingCopy(_ item: LibraryItem) async throws -> LibraryItem {
        let dupeAndFormats = try findDuplicateAndExtraFormats(newItem: item)
        
        if let (match, extraFormats) = dupeAndFormats {
            if extraFormats.isEmpty { return match }
            
            do {
                if match.ownedFormats == nil {
                    match.ownedFormats = DiscFormat.sortList(extraFormats)
                } else {
                    var formatsList = match.ownedFormats!
                    formatsList.append(contentsOf: extraFormats)
                    match.ownedFormats = DiscFormat.sortList(formatsList)
                }
                
                try self.modelContainer.mainContext.save()
                return match
            } catch {
                self.modelContainer.mainContext.rollback()
                throw error
            }
        } else {
            throw LibraryError.duplicateNotFound
        }
    }
    
    func deleteFromLibrary(_ item: LibraryItem) throws {
        do {
            self.modelContainer.mainContext.delete(item)
            try self.modelContainer.mainContext.save()
        } catch {
            self.modelContainer.mainContext.rollback()
            throw error
        }
    }
    
    private func savePoster(item: LibraryItem) {
        if let posterURL = item.posterURL {
            Task {
                do {
                    try await self.posterService.savePoster(persistentModelID: item.persistentModelID, posterURL: posterURL)
                } catch {
                    Self.logger.error("Failed to save poster for \(posterURL): \(error.localizedDescription)")
                }
            }
        }
    }
    
    private func checkForDuplicate(item: LibraryItem, skipCheck: Bool) async throws {
        guard !skipCheck else { return }
        
        let duplicates: [LibraryItem]?
        
        if item.upc != nil || item.ean != nil {
            if let (_, extraFormats) = try findDuplicateAndExtraFormats(newItem: item) {
                if extraFormats.isEmpty { throw LibraryError.duplicate }
                throw LibraryError.extraFormat(formats: extraFormats)
            }
            
            if let titleDuplicates = try findCopiesByTitle(kind: item.kind, tmdbId: item.tmdbId) {
                let formats = DiscFormat.sortList(titleDuplicates.flatMap({ $0.ownedFormats ?? [] }).unique())
                throw LibraryError.ownedInOtherFormats(formats: formats)
            }
            
            return
        } else {
            duplicates = try findCopiesByTitle(kind: item.kind, tmdbId: item.tmdbId)
        }
        
        guard let matches = duplicates else { return }
        guard let selectedFormats = item.ownedFormats else { return }
        
        let existingOwnedFormats = Set(matches.flatMap({ $0.ownedFormats ?? [] }))
        
        if existingOwnedFormats.isDisjoint(with: selectedFormats) {
            throw LibraryError.ownedInOtherFormats(formats: DiscFormat.sortList(Array(existingOwnedFormats)))
        }
        
        throw LibraryError.duplicate
    }
    
    private func findDuplicateAndExtraFormats(newItem: LibraryItem) throws -> (match: LibraryItem, extraFormats: [DiscFormat.RawValue])? {
        let barcodeMatches: [LibraryItem]? = if let upcMatch = try findCopiesWithBarcode(newItem.upc) {
            upcMatch
        } else {
            try findCopiesWithBarcode(newItem.ean)
        }
        
        guard let barcodeMatches else { return nil }
        let newOwnedFormats = newItem.ownedFormats ?? []
        
        let titleMatches = barcodeMatches.filter { ($0.kind, $0.tmdbId) == (newItem.kind, newItem.tmdbId) }
        guard !titleMatches.isEmpty else { return nil }
        
        let copies: [(match: LibraryItem, extraFormats: [DiscFormat.RawValue])] = titleMatches.map {
            guard let ownedFormats = $0.ownedFormats else { return ($0, newOwnedFormats) }
            let extraFormats = newOwnedFormats.filter { !ownedFormats.contains($0) }
            return (match: $0, extraFormats: extraFormats)
        }
        
        let sortedCopies = copies.sorted { lhs, rhs in
            let lhsCount = lhs.extraFormats.count
            let rhsCount = rhs.extraFormats.count
            
            if lhsCount != rhsCount {
                return lhsCount < rhsCount
            }
            
            return lhs.match.dateAdded > rhs.match.dateAdded
        }
        
        return sortedCopies.first
    }
}
