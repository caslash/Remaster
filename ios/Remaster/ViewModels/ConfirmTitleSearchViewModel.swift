//
//  ConfirmTitleSearchView.swift
//  Remaster
//
//  Created by Cameron Slash on 11/29/26.
//

import FactoryKit
import Foundation
import Observation

@Observable
public class ConfirmTitleSearchViewModel {
    @ObservationIgnored @Injected(\.libraryService) private var libraryService: any LibraryManaging
    
    public var title: Title
    public var ownedFormats: Set<DiscFormat> = []
    
    public var libraryError: LibraryError?
    public var isDuplicate: Bool = false
    public var error: any Error?
    public var isSaving: Bool = false
    public var savedItem: LibraryItem?
    public var updatedItem: LibraryItem?
    
    init(title: Title) {
        self.title = title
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
                self.isDuplicate = true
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
    
    private func buildLibraryItem() -> LibraryItem {
        let edition = Edition(id: UUID().uuidString, barcodes: Barcodes(), upcTitle: title.name, editionFlags: EditionFlags(), title: title, unmatchedTitle: false)
        
        let libraryItem = LibraryItem(upc: nil, ean: nil, kind: self.title.kind.rawValue, tmdbId: self.title.tmdbId, ownedFormats: self.ownedFormats.map { $0.rawValue }, edition: edition)
        
        return libraryItem
    }
}
