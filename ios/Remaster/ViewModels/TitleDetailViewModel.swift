//
//  TitleDetailViewModel.swift
//  Remaster
//
//  Created by Cameron Slash on 12/7/26.
//

import FactoryKit
import Foundation
import Observation
import SwiftData
import UIKit

@Observable
public class TitleDetailViewModel {
    @ObservationIgnored @Injected(\.libraryService) private var libraryService: any LibraryManaging
    @ObservationIgnored @Injected(\.posterService) private var posterService: any PosterStore
    
    public var title: Title
    public var posterImage: UIImage?
    public var error: Error?
    
    public private(set) var copies: [Copy]
    
    public var kind: Kind? {
        if let kindString = self.title.kind {
            return Kind(rawValue: kindString)
        }
        return nil
    }
    
    public var highestFormat: DiscFormat? {
        let allCopiesFormats = DiscFormat.sortList(self.title.copies.flatMap { $0.ownedFormats ?? [] }.unique())
        
        guard let highestFormatString = allCopiesFormats.first else { return nil }
        
        return DiscFormat(rawValue: highestFormatString)
    }
    
    init(title: Title) {
        self.title = title
        self.copies = title.copies
    }
    
    public func fetchPoster() {
        Task {
            self.posterImage = await self.posterService.getPoster(persistentModelID: self.title.persistentModelID)
        }
    }
    
    public func refreshCopies() {
        self.copies = (try? self.libraryService.findCopiesByTitle(kind: self.title.kind, tmdbId: self.title.tmdbId)) ?? title.copies
    }
    
    public func observeLibraryChanges() async {
        self.refreshCopies()
        for await _ in NotificationCenter.default.notifications(named: ModelContext.didSave) {
            self.refreshCopies()
        }
    }
    
    public func deleteTitle(onComplete: @escaping () -> Void) {
        do {
            try self.libraryService.deleteFromLibrary(self.title)
            onComplete()
        } catch {
            self.error = error
        }
    }
}
