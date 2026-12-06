//
//  ConfirmScanViewModel.swift
//  Remaster
//
//  Created by Cameron Slash on 11/19/26.
//

import FactoryKit
import Foundation
import Observation

@Observable
public class ConfirmScanViewModel {
    @ObservationIgnored @Injected(\.libraryService) private var libraryService: any LibraryManaging
    public var edition: Edition
    
    public var discFormat: DiscFormat? {
        didSet {
            includesOtherFormats = true
        }
    }
    public var hdrFormats: String { getEditionHDRText() }
    
    public var selectedFormatIncludedAndHasLeftover: Bool { getFormatIncludedAndHasLeftover() }
    public var secondFormatName: String? { getSecondFormatName() }
    public var includesOtherFormats: Bool = true
    
    public var titleNotConfirmed: Bool { edition.title == nil }
    public var someDetailsMissing: Bool { edition.title != nil && (edition.hdr == nil || (edition.packaging == nil || edition.packaging!.allNil)) }
    
    public var ownedFormats: [DiscFormat] { getOwnedFormats() }
    
    public var libraryError: LibraryError?
    public var isDuplicate: Bool = false
    public var duplicateItem: LibraryItem? = nil
    public var error: any Error?
    public var isSaving: Bool = false
    public var savedItem: LibraryItem?
    public var updatedItem: LibraryItem?
    
    public var hasBarcodeMatch: Bool = false
    public var titleDuplicates: [LibraryItem]?
    public var titleDuplicateOwnedFormats: [DiscFormat.RawValue] {
        let formats = self.titleDuplicates?.map { $0.ownedFormats }.flatMap { $0 ?? [] } ?? []
        return DiscFormat.sortList(formats.unique())
    }
    
    public init(edition: Edition) {
        self.edition = edition
        self.discFormat = edition.format
        self.fetchCopiesWithMatchingTitle(kind: edition.title?.kind.rawValue ?? edition.kind?.rawValue, tmdbId: edition.title?.tmdbId)
    }
    
    public func saveToLibrary(isRetry: Bool = false) {
        self.isSaving = true
        
        Task {
            let item = buildLibraryItem()
            
            var failure: Error?
            
            do {
                try await self.libraryService.addToLibrary(item, forceDuplicate: isRetry)
            } catch {
                failure = error
            }
            
            if failure == nil {
                self.savedItem = item
            }
            
            if let libraryFailure = failure as? LibraryError {
                self.libraryError = libraryFailure
                if libraryFailure == .duplicate {
                    self.duplicateItem = item
                } else {
                    self.isDuplicate = true
                }
            } else if let failure {
                self.error = failure
            }
            
            self.isSaving = false
        }
    }
    
    public func addFormatsToExistingCopy() {
        self.isSaving = true
        
        Task {
            let item = buildLibraryItem()
            
            var failure: Error?
            
            var updatedCopy: LibraryItem? = nil
            
            do {
                updatedCopy = try await self.libraryService.addFormatsToExistingCopy(item)
            } catch {
                failure = error
            }
            
            if failure == nil {
                self.updatedItem = updatedCopy
            }
            
            if let failure {
                self.error = failure
            }
            
            self.isSaving = false
        }
    }
    
    public func updateEditionTitle(_ title: Title) {
        self.edition.title = title
        self.fetchCopiesWithMatchingTitle(kind: title.kind.rawValue, tmdbId: title.tmdbId)
    }
    
    private func fetchCopiesWithMatchingTitle(kind: String?, tmdbId: String?) {
        self.hasBarcodeMatch = false
        let titleMatches = try? self.libraryService.findCopiesByTitle(kind: kind, tmdbId: tmdbId)
        let scannedBarcodes = [self.edition.barcodes.upc, self.edition.barcodes.ean].compactMap { $0 }

        self.titleDuplicates = titleMatches?.filter { copy in
            let copyBarcodes = [copy.upc, copy.ean].compactMap { $0 }
            if copyBarcodes.contains(where: scannedBarcodes.contains) {
                self.hasBarcodeMatch = true
                return false
            }
            return true
        }
    }
    
    private func buildLibraryItem() -> LibraryItem {
        let item: LibraryItem = .init(upc: self.edition.barcodes.upc, ean: self.edition.barcodes.ean, kind: self.edition.title?.kind.rawValue, tmdbId: self.edition.title?.tmdbId, ownedFormats: self.ownedFormats.map { $0.rawValue }, edition: self.edition)
        
        return item
    }
    
    private func getEditionHDRText() -> String {
        guard let formats = edition.hdr else { return "Unknown" }
        if formats.isEmpty { return "SDR" }
        
        return formats.map { $0.rawValue }.joined(separator: ", ")
    }
    
    private func getDiscContentFormats() -> [DiscFormat] {
        return (edition.discContents ?? []).map { $0.format }.unique().sorted()
    }
    
    private func getLeftoverFormats() -> [DiscFormat] {
        return getDiscContentFormats().filter { $0 != discFormat }
    }
    
    private func getFormatIncludedAndHasLeftover() -> Bool {
        guard let discFormat else { return false }
        let discContentFormats = getDiscContentFormats()
        let selectedFormatIncluded = discContentFormats.contains(discFormat)
        let hasLeftover = getLeftoverFormats().count > 0
        return selectedFormatIncluded && hasLeftover
    }
    
    private func getSecondFormatName() -> String? {
        let formats = getLeftoverFormats()
        return discFormat == nil || formats.isEmpty ? nil : formats.map { $0.rawValue }.joined(separator: ", ")
    }
    
    private func getOwnedFormats() -> [DiscFormat] {
        guard let discFormat = discFormat else { return [] }
        
        return includesOtherFormats && selectedFormatIncludedAndHasLeftover ? [discFormat] + getLeftoverFormats() : [discFormat]
    }
}
