//
//  CopyDetailViewModel.swift
//  Remaster
//
//  Created by Cameron Slash on 11/23/26.
//

import FactoryKit
import Foundation
import Observation
import SwiftData
import UIKit

@Observable
public class CopyDetailViewModel {
    @ObservationIgnored @Injected(\.libraryService) private var libraryService: any LibraryManaging
    @ObservationIgnored @Injected(\.posterService) private var posterService: any PosterStore
    
    public var copy: Copy
    public var edition: Edition?
    public var posterImage: UIImage?
    
    public var kind: Kind? {
        if let kindString = copy.kind {
            return Kind(rawValue: kindString)
        }
        
        return edition?.kind ?? edition?.title?.kind
    }
    
    public var barcode: String? {
        copy.upc ?? copy.ean
    }
    
    public var wasAddedByTitleSearch: Bool {
        copy.editionData == nil
    }
    
    public var highestFormat: DiscFormat? {
        guard let ownedFormats = copy.ownedFormats, let highestFormatString = DiscFormat.sortList(ownedFormats).first else { return edition?.format }
        
        return DiscFormat(rawValue: highestFormatString)
    }
    
    public var error: Error?
    
    public private(set) var copies: Int = 0
    
    init(copy: Copy) {
        self.copy = copy
        self.edition = copy.getEdition()
    }
    
    public func fetchPoster() {
        Task {
            self.posterImage = await self.posterService.getPoster(persistentModelID: copy.persistentModelID)
        }
    }
    
    public func refreshCopies() {
        self.copies = (try? libraryService.findAmountOfCopiesWithBarcode(upc: copy.upc, ean: copy.ean)) ?? 0
    }

    public func observeLibraryChanges() async {
        refreshCopies()
        for await _ in NotificationCenter.default.notifications(named: ModelContext.didSave) {
            refreshCopies()
        }
    }
    
    public func updateEditionTitle(_ title: TMDBTitle) {
        do {
            try self.libraryService.updateTitle(self.copy, title: title)
            self.edition = self.copy.getEdition()
        } catch {
            self.error = error
        }
    }
    
    public func deleteCopy(onComplete: @escaping () -> Void) {
        do {
            try self.libraryService.deleteFromLibrary(copy)
            onComplete()
        } catch {
            self.error = error
        }
    }
}
