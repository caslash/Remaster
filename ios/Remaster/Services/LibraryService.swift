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

    func addToLibrary(_ copy: Copy, forceDuplicate: Bool = false) async throws {
        do {
            try await self.checkForDuplicate(copy: copy, skipCheck: forceDuplicate)
            
            if copy.ownedFormats != nil {
                copy.ownedFormats = DiscFormat.sortList(copy.ownedFormats!)
            }
            
            if let title = try self.findTitle(kind: copy.kind, tmdbId: copy.tmdbId) {
                title.updatedAt = .now
                copy.title = title
            } else {
                copy.title = Title(
                    displayTitle: copy.getEdition()?.title?.name ?? copy.displayTitle ?? "Unknown",
                    year: copy.year,
                    posterURL: copy.posterURL,
                    kind: copy.kind,
                    tmdbId: copy.tmdbId
                )
            }
            
            self.modelContainer.mainContext.insert(copy)
            try self.modelContainer.mainContext.save()
        } catch {
            self.modelContainer.mainContext.rollback()
            throw error
        }
        
        self.savePoster(copy: copy)
    }
    
    func updateTitle(_ copy: Copy, title: TMDBTitle) throws {
        do {
            if var copyEdition = copy.getEdition() {
                copyEdition.title = title
                copy.editionData = try JSONEncoder().encode(copyEdition)
            }
            
            copy.posterURL = title.posterURL ?? copy.posterURL
            copy.year = title.year ?? copy.year
            copy.kind = title.kind.rawValue
            copy.tmdbId = title.tmdbId
            
            let oldTitle = copy.title
            
            if let newTitle = try findTitle(kind: title.kind.rawValue, tmdbId: title.tmdbId) {
                newTitle.updatedAt = .now
                copy.title = newTitle
            } else {
                copy.title = Title(
                    displayTitle: title.name,
                    year: copy.year,
                    posterURL: copy.posterURL,
                    kind: title.kind.rawValue,
                    tmdbId: title.tmdbId
                )
            }
            
            if let oldTitle, oldTitle.copies.isEmpty {
                self.modelContainer.mainContext.delete(oldTitle)
            }
            
            try self.modelContainer.mainContext.save()
        } catch {
            self.modelContainer.mainContext.rollback()
            throw error
        }
        
        self.savePoster(copy: copy)
    }

    func findCopiesWithBarcode(_ barcode: String?) throws -> [Copy]? {
        guard let barcode else { return nil }
        let descriptor: FetchDescriptor<Copy> = .init(predicate: #Predicate { $0.upc == barcode || $0.ean == barcode }, sortBy: [
            SortDescriptor(\.dateAdded, order: .reverse)
        ])
        let copies = try self.modelContainer.mainContext.fetch(descriptor)
        return copies.isEmpty ? nil : copies
    }
    
    func findAmountOfCopiesWithBarcode(upc: String?, ean: String?) throws -> Int {
        guard upc != nil || ean != nil else { return 0 }
        let descriptor: FetchDescriptor<Copy> = .init(predicate: #Predicate {
            ($0.upc != nil && $0.upc == upc) || ($0.ean != nil && $0.ean == ean)
        })
        return try self.modelContainer.mainContext.fetchCount(descriptor)
    }

    func findCopiesByTitle(kind: String?, tmdbId: String?) throws -> [Copy]? {
        guard let kind, let tmdbId else { return nil }
        let descriptor: FetchDescriptor<Copy> = .init(predicate: #Predicate { $0.kind == kind && $0.tmdbId == tmdbId })
        let copies = try self.modelContainer.mainContext.fetch(descriptor)
        return copies.isEmpty ? nil : copies
    }
    
    func findTitle(kind: Kind.RawValue?, tmdbId: String?) throws -> Title? {
        guard let tmdbId else { return nil }
        let descriptor: FetchDescriptor<Title> = .init(predicate: #Predicate { $0.kind == kind && $0.tmdbId == tmdbId })
        return try self.modelContainer.mainContext.fetch(descriptor).first
    }
    
    func addFormatsToExistingCopy(_ copy: Copy) async throws -> Copy {
        let dupeAndFormats = try findDuplicateAndExtraFormats(newCopy: copy)
        
        if let (match, extraFormats) = dupeAndFormats {
            if extraFormats.isEmpty { return match }
            
            do {
                if match.ownedFormats == nil {
                    match.ownedFormats = DiscFormat.sortList(extraFormats)
                } else {
                    var formatsList = match.ownedFormats!
                    formatsList.append(contentsOf: extraFormats)
                    match.ownedFormats = DiscFormat.sortList(formatsList.unique())
                }
                
                if match.wasFormatsEdited {
                    var editableFields = match.getEditableFields()
                    let userFormats: [DiscFormat.RawValue] = editableFields?.formats?.userFormats?.map({ $0.rawValue }) ?? []
                    editableFields?.formats?.userFormats = DiscFormat.sortList((extraFormats + userFormats).unique()).compactMap(DiscFormat.init)
                    try match.setEditableFields(editableFields)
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
    
    func deleteFromLibrary(_ copy: Copy) throws {
        let title = copy.title
        
        do {
            self.modelContainer.mainContext.delete(copy)
            
            if let title, title.copies.filter({ $0 != copy }).isEmpty { self.modelContainer.mainContext.delete(title) }
            
            try self.modelContainer.mainContext.save()
        } catch {
            self.modelContainer.mainContext.rollback()
            throw error
        }
    }
    
    func deleteFromLibrary(_ title: Title) throws {
        do {
            self.modelContainer.mainContext.delete(title)
            try self.modelContainer.mainContext.save()
        } catch {
            self.modelContainer.mainContext.rollback()
            throw error
        }
    }
    
    func save() throws {
        do {
            try self.modelContainer.mainContext.save()
        } catch {
            self.modelContainer.mainContext.rollback()
            throw error
        }
    }
    
    private func savePoster(copy: Copy) {
        if let title = copy.title, let posterURL = title.posterURL {
            Task {
                do {
                    try await self.posterService.savePoster(persistentModelID: title.persistentModelID, posterURL: posterURL)
                } catch {
                    Self.logger.error("Failed to save poster for \(posterURL): \(error.localizedDescription)")
                }
            }
        }
    }
    
    private func checkForDuplicate(copy: Copy, skipCheck: Bool) async throws {
        guard !skipCheck else { return }
        
        let duplicates: [Copy]?
        
        if copy.upc != nil || copy.ean != nil {
            if let (_, extraFormats) = try findDuplicateAndExtraFormats(newCopy: copy) {
                if extraFormats.isEmpty { throw LibraryError.duplicate }
                throw LibraryError.extraFormat(formats: extraFormats)
            }
            
            if let titleDuplicates = try findTitleDuplicates(of: copy) {
                let formats = DiscFormat.sortList(titleDuplicates.flatMap({ $0.effectiveFormats?.map({ $0.rawValue }) ?? [] }).unique())
                throw LibraryError.ownedInOtherFormats(formats: formats)
            }
            
            return
        } else {
            duplicates = try findTitleDuplicates(of: copy)
        }
        
        guard let matches = duplicates else { return }
        guard let selectedFormats = copy.ownedFormats else { return }
        
        let existingOwnedFormats = Set(matches.flatMap({ $0.effectiveFormats?.map({ $0.rawValue }) ?? [] }))
        
        if existingOwnedFormats.isDisjoint(with: selectedFormats) {
            throw LibraryError.ownedInOtherFormats(formats: DiscFormat.sortList(Array(existingOwnedFormats)))
        }
        
        throw LibraryError.duplicate
    }

    private func findTitleDuplicates(of copy: Copy) throws -> [Copy]? {
        guard let matches = try findCopiesByTitle(kind: copy.kind, tmdbId: copy.tmdbId) else { return nil }
        guard copy.kind == Kind.tv.rawValue else { return matches }

        let scope = copy.getSeasonScope()
        let overlapping = matches.filter {
            guard let scope, case .specific(let ownedSeasons) = $0.getSeasonScope() else { return true }
            return scope.doesSelectionOverlap(with: ownedSeasons)
        }
        return overlapping.isEmpty ? nil : overlapping
    }

    private func findDuplicateAndExtraFormats(newCopy: Copy) throws -> (match: Copy, extraFormats: [DiscFormat.RawValue])? {
        let barcodeMatches: [Copy]? = if let upcMatch = try findCopiesWithBarcode(newCopy.upc) {
            upcMatch
        } else {
            try findCopiesWithBarcode(newCopy.ean)
        }
        
        guard let barcodeMatches else { return nil }
        let newOwnedFormats = newCopy.ownedFormats ?? []
        
        let titleMatches = barcodeMatches.filter { ($0.kind, $0.tmdbId) == (newCopy.kind, newCopy.tmdbId) }
        guard !titleMatches.isEmpty else { return nil }
        
        let copies: [(match: Copy, extraFormats: [DiscFormat.RawValue])] = titleMatches.map {
            guard let ownedFormats = $0.effectiveFormats?.map({ $0.rawValue }) else { return ($0, newOwnedFormats) }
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
