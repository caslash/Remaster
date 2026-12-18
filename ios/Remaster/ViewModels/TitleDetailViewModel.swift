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
    
    private let defaults = UserDefaults.standard
    private let movieSortModeKey = "titleDetailSortMode"
    private let showSortModeKey = "showTitleDetailSortMode"
    
    private var sortModeKey: String
    
    public var title: Title
    public var posterImage: UIImage?
    public var error: Error?
    
    public private(set) var copies: [Copy]
    
    public var sortMode: TitleDetailSortMode {
        didSet {
            self.refreshCopies()
            
            self.defaults.set(self.sortMode.rawValue, forKey: self.sortModeKey)
        }
    }
    
    public var sortModeOptions: [TitleDetailSortMode] {
        if self.isTV {
            return TitleDetailSortMode.allCases
        }
        return [.newestFirst, .bestFirst]
    }
    
    public var kind: Kind? {
        if let kindString = self.title.kind {
            return Kind(rawValue: kindString)
        }
        return nil
    }
    
    public var highestFormat: DiscFormat? {
        let allCopiesFormats = DiscFormat.sortList(self.title.copies.flatMap { $0.effectiveFormats?.map({ $0.rawValue }) ?? [] }.unique())
        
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
    
    public var isTV: Bool
    
    public var titleSeasonScope: SeasonScope? {
        return self.title.getSeasonScope()
    }
    
    public var ownedSeasons: Set<Int>? {
        if case .specific(let seasons) = self.titleSeasonScope {
            return seasons
        }
        
        return nil
    }
    
    public var ownedSeasonsLabel: String {
        if let ownedSeasons {
            return "\(ownedSeasons.rangeLabel) (\(String(AttributedString(localized: "^[\(ownedSeasons.count) season](inflect: true)").characters)))"
        } else {
            return "Complete series"
        }
    }
    
    public var sharedSeasons: [Int: Int] {
        let seasons = self.copies.compactMap { $0.getSeasonScope()?.seasons }
        
        return Dictionary(seasons.joined().map { ($0, 1) }, uniquingKeysWith: +).filter { $0.value > 1 }
    }

    public var sharedSeasonsNote: String? {
        let sharedSeasons = self.sharedSeasons

        guard self.ownedSeasons != nil, !sharedSeasons.isEmpty else { return nil }

        let seasonNumbers = Set(sharedSeasons.keys)
        let copyCounts = Set(sharedSeasons.values)

        if seasonNumbers.count == 1, let copyCount = copyCounts.first {
            let copies = String(AttributedString(localized: "^[\(copyCount) copy](inflect: true)").characters)

            return String(localized: "Season \(seasonNumbers.rangeLabel) is on \(copies). It counts once.")
        }

        if copyCounts.count == 1, let copyCount = copyCounts.first {
            let copies = String(AttributedString(localized: "^[\(copyCount) copy](inflect: true)").characters)

            return String(localized: "Seasons \(seasonNumbers.rangeLabel) are on \(copies). They count once.")
        }

        return String(localized: "Seasons \(seasonNumbers.rangeLabel) are on more than one copy. They count once.")
    }
    
    init(title: Title) {
        self.title = title
        self.copies = title.copies
        
        let isTV = title.kind == Kind.tv.rawValue
        self.isTV = isTV
        
        let sortModeKey = isTV ? self.showSortModeKey : self.movieSortModeKey
        self.sortModeKey = sortModeKey
        
        let defaultSortMode = isTV ? TitleDetailSortMode.bySeason.rawValue : TitleDetailSortMode.bestFirst.rawValue
        
        let sortModeString = UserDefaults.standard.string(forKey: sortModeKey) ?? defaultSortMode
        
        if let sortMode = TitleDetailSortMode(rawValue: sortModeString) {
            self.sortMode = sortMode
        } else {
            self.sortMode = isTV ? .bySeason : .bestFirst
        }
        
        self.refreshCopies()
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
    
    public func getCopySeasonOverlapNote(_ copy: Copy) -> String? {
        guard copy.kind == Kind.tv.rawValue,
              let seasonScope = copy.getSeasonScope(),
              let seasons = seasonScope.seasons,
              !seasons.isEmpty else { return nil }
        
        var matchingCopies: [Copy] = []
        var strictSupersets: [Copy] = []
        
        for otherCopy in self.copies.filter({ $0.persistentModelID != copy.persistentModelID }) {
            if let otherCopySeasonScope = otherCopy.getSeasonScope(),
               let otherCopySeasons = otherCopySeasonScope.seasons {
                if seasons.isStrictSubset(of: otherCopySeasons) {
                    strictSupersets.append(otherCopy)
                } else if seasons == otherCopySeasons {
                    matchingCopies.append(otherCopy)
                }
            }
        }
        
        let isSingular = seasons.count == 1
        let selectionText = seasonScope.selectionText

        let otherCopyCount = strictSupersets.count + matchingCopies.count

        if otherCopyCount > 1 {
            let copyCount = otherCopyCount + 1
            let copies = String(AttributedString(localized: "^[\(copyCount) copy](inflect: true)").characters)

            return isSingular ?
                String(localized: "\(selectionText) is on \(copies). It counts once.") :
                String(localized: "\(selectionText) are on \(copies). They count once.")
        }

        if let supersetScope = strictSupersets.first?.getSeasonScope() {
            let supersetText = supersetScope.selectionText

            return isSingular ?
                String(localized: "\(selectionText) is also in \(supersetText). It counts once.") :
                String(localized: "\(selectionText) are also in \(supersetText). They count once.")
        }

        if !matchingCopies.isEmpty {
            return isSingular ?
                String(localized: "\(selectionText) is also on another copy. It counts once.") :
                String(localized: "\(selectionText) are also on another copy. They count once.")
        }

        return nil
    }
    
    private func refreshCopies() {
        self.copies = self.title.copies.sorted { lhs, rhs in
            switch self.sortMode {
            case .newestFirst: return lhs.dateAdded > rhs.dateAdded
            case .bestFirst: return self.compareFormats(lhs, rhs)
            case .bySeason: return self.compareSeasons(lhs, rhs)
            }
        }
    }
    
    private func compareFormats(_ lhs: Copy, _ rhs: Copy) -> Bool {
        let lFormat = lhs.effectiveFormats?.first
        let rFormat = rhs.effectiveFormats?.first
        if lFormat != rFormat {
            return self.ranksAbove(lFormat, rFormat)
        }

        let lHDR = lhs.effectiveHDRFormats?.max()
        let rHDR = rhs.effectiveHDRFormats?.max()
        if lHDR != rHDR {
            return self.ranksAbove(lHDR, rHDR)
        }

        return lhs.dateAdded > rhs.dateAdded
    }
    
    private func compareSeasons(_ lhs: Copy, _ rhs: Copy) -> Bool {
        let lSeasonScope = lhs.getSeasonScope()
        let rSeasonScope = rhs.getSeasonScope()
        
        guard lSeasonScope != rSeasonScope else { return self.compareFormats(lhs, rhs) }
        
        guard let lSeasonScope, let rSeasonScope else {
            return lSeasonScope == nil ? false : true
        }
        
        if lSeasonScope == SeasonScope.complete { return true }
        if rSeasonScope == SeasonScope.complete { return false }
        
        if case .specific(let lSeasons) = lSeasonScope, case .specific(let rSeasons) = rSeasonScope {
            guard let lFirstSeason = lSeasons.min(),
                  let rFirstSeason = rSeasons.min(),
                  lFirstSeason != rFirstSeason
                    else { return self.compareFormats(lhs, rhs) }
            
            return lFirstSeason < rFirstSeason
        }
        
        return false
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
    case newestFirst, bestFirst, bySeason
    
    public var id: Self { self }
    public var displayName: String {
        switch self {
        case .newestFirst: return "Newest First"
        case .bestFirst: return "Best First"
        case .bySeason: return "By Season"
        }
    }
}
