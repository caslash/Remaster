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
    
    public var completeSeries: Bool = false
    public var seasonNote: String = ""
    
    init(title: Title) {
        self.title = title
    }
    
    public func saveToLibrary(isRetry: Bool = false) {
        self.isSaving = true
        
        Task {
            let trimmedSeasonNote = seasonNote.trimmingCharacters(in: .whitespacesAndNewlines)
            let finalSeasonNote = completeSeries ? "Complete Series" : trimmedSeasonNote.isEmpty ? nil : trimmedSeasonNote
            let item = LibraryItem(title: title,
                                   ownedFormats: self.ownedFormats.map { $0.rawValue },
                                   seasonNote: title.kind == .tv ? finalSeasonNote : nil)
            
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
}
