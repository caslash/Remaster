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
    
    public var sortMode: TitleDetailSortMode {
        didSet {
            self.refreshCopies()
            let encoder = JSONEncoder()
            if let encoded = try? encoder.encode(sortMode) {
                UserDefaults.standard.set(encoded, forKey: "titleDetailSortMode")
            }
        }
    }
    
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
    
    public var copy: Copy? {
        if self.title.copies.count == 1 {
            return self.title.copies.first
        }
        return nil
    }
    
    public var copyUPCTitle: String? {
        if let copy {
            return copy.getEdition()?.upcTitle
        }
        return nil
    }
    
    public var distributor: String? {
        if let copy {
            return copy.getEdition()?.distributor
        }
        return nil
    }
    
    init(title: Title) {
        self.title = title
        self.copies = title.copies
        self.sortMode = .bestFirst
        
        if let sortMode = UserDefaults.standard.data(forKey: "titleDetailSortMode") {
            let decoder = JSONDecoder()
            if let decoded = try? decoder.decode(TitleDetailSortMode.self, from: sortMode) {
                self.sortMode = decoded
            }
        }
    }
    
    public func fetchPoster() {
        Task {
            self.posterImage = await self.posterService.getPoster(persistentModelID: self.title.persistentModelID)
        }
    }
    
    public func observeLibraryChanges() async {
        self.refreshCopies()
        for await _ in NotificationCenter.default.notifications(named: ModelContext.didSave) {
            self.refreshCopies()
        }
    }
    
    public func updateTitle(_ tmdbTitle: TMDBTitle, onComplete: @escaping (Title) -> Void) {
        guard let copy else { return }
        do {
            try self.libraryService.updateTitle(copy, title: tmdbTitle)
            if let newTitle = copy.title {
                onComplete(newTitle)
            }
        } catch {
            self.error = error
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
    
    private func refreshCopies() {
        self.copies = self.title.copies.sorted { lhs, rhs in
            switch self.sortMode {
            case .newestFirst: return lhs.dateAdded > rhs.dateAdded
            case .bestFirst: return self.compareFormats(lhs, rhs)
            }
        }
    }
    
    private func compareFormats(_ lhs: Copy, _ rhs: Copy) -> Bool {
        let lFormat = lhs.ownedFormats?.first.flatMap(DiscFormat.init(rawValue:))
        let rFormat = rhs.ownedFormats?.first.flatMap(DiscFormat.init(rawValue:))
        if lFormat != rFormat {
            return self.ranksAbove(lFormat, rFormat)
        }

        let lHDR = lhs.getEdition()?.hdr?.max()
        let rHDR = rhs.getEdition()?.hdr?.max()
        if lHDR != rHDR {
            return self.ranksAbove(lHDR, rHDR)
        }

        return lhs.dateAdded > rhs.dateAdded
    }

    private func ranksAbove<T: Comparable>(_ lhs: T?, _ rhs: T?) -> Bool {
        switch (lhs, rhs) {
        case let (l?, r?): return l > r
        case (_?, nil): return true
        case (nil, _): return false
        }
    }
}

public enum TitleDetailSortMode: String, CaseIterable, Codable, Identifiable {
    case newestFirst, bestFirst
    
    public var id: Self { self }
    public var displayName: String {
        switch self {
        case .newestFirst: return "Newest First"
        case .bestFirst: return "Best First"
        }
    }
}
