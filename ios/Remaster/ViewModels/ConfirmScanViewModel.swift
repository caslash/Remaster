//
//  ConfirmScanViewModel.swift
//  Remaster
//
//  Created by Cameron Slash on 11/19/26.
//

import FactoryKit
import Foundation
import Observation
import OrderedCollections

@Observable
public class ConfirmScanViewModel {
    @ObservationIgnored @Injected(\.libraryService) private var libraryService: any LibraryManaging
    @ObservationIgnored @Injected(\.titleService) private var titleService: any TitleServicing
    @ObservationIgnored private var seasonsTask: Task<Void, Never>?
    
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
    public var duplicateCopy: Copy? = nil
    public var error: any Error?
    public var isSaving: Bool = false
    public var savedCopy: Copy?
    public var updatedCopy: Copy?
    
    public var hasBarcodeMatch: Bool = false
    public var titleDuplicates: [Copy]?
    public var titleDuplicateOwnedFormats: [DiscFormat.RawValue] {
        let formats = self.titleDuplicates?.map { $0.effectiveFormats?.map({ $0.rawValue }) }.flatMap { $0 ?? [] } ?? []
        return DiscFormat.sortList(formats.unique())
    }
    
    public var isTV: Bool {
        if let title = self.edition.title {
            return title.kind == .tv
        } else {
            return self.edition.kind == .tv
        }
    }
    
    public var seasonScope: SeasonScope?
    public var parsedSeasonScope: SeasonScope?
    public var numberOfSeasons: Int?
    public var seasonSelection: OrderedSet<Int> {
        get {
            switch seasonScope {
            case .complete: return self.numberOfSeasons.map { OrderedSet(1...max($0, 1)) } ?? []
            case .specific(let seasons): return seasons
            case nil: return []
            }
        }
        set {
            guard case .specific = self.seasonScope else { return }
            self.seasonScope = .specific(seasons: newValue)
        }
    }
    public var isLoadingSeasons: Bool = false
    
    public var isSeasonNotSelected: Bool { self.isTV && (self.seasonScope.map { $0.isSpecific && self.seasonSelection.isEmpty } ?? true) }
    
    public var isPrimaryButtonDisabled: Bool {
        self.discFormat == nil ||
        self.isSaving ||
        self.isSeasonNotSelected
    }
    
    public init(edition: Edition) {
        self.edition = edition
        self.discFormat = edition.format
        self.fetchCopiesWithMatchingTitle(kind: edition.title?.kind.rawValue ?? edition.kind?.rawValue, tmdbId: edition.title?.tmdbId)
        
        let upcSeasonScope = SeasonScope(upcTitle: edition.upcTitle)
        self.seasonScope = upcSeasonScope
        self.parsedSeasonScope = upcSeasonScope
    }
    
    deinit {
        seasonsTask?.cancel()
    }
    
    public func saveToLibrary(isRetry: Bool = false) {
        self.isSaving = true
        
        Task {
            var copy: Copy?
            
            var failure: Error?
            
            do {
                let newCopy = try buildCopy()
                copy = newCopy
                try await self.libraryService.addToLibrary(newCopy, forceDuplicate: isRetry)
            } catch {
                failure = error
            }
            
            if failure == nil {
                self.savedCopy = copy
            }
            
            if let libraryFailure = failure as? LibraryError {
                self.libraryError = libraryFailure
                if libraryFailure == .duplicate {
                    self.duplicateCopy = copy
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
            var failure: Error?
            
            var updatedCopy: Copy? = nil
            
            do {
                let copy = try buildCopy()
                updatedCopy = try await self.libraryService.addFormatsToExistingCopy(copy)
            } catch {
                failure = error
            }
            
            if failure == nil {
                self.updatedCopy = updatedCopy
            }
            
            if let failure {
                self.error = failure
            }
            
            self.isSaving = false
        }
    }
    
    public func updateEditionTitle(_ title: TMDBTitle) {
        self.edition.title = title
        self.fetchCopiesWithMatchingTitle(kind: title.kind.rawValue, tmdbId: title.tmdbId)
        self.numberOfSeasons = nil
        self.seasonSelection = []
        self.seasonScope = SeasonScope(upcTitle: self.edition.upcTitle)
        self.loadNumberOfSeasons()
    }
    
    public func loadNumberOfSeasons() {
        self.seasonsTask?.cancel()
        self.seasonsTask = nil
        self.isLoadingSeasons = false
        
        guard self.isTV, let tmdbId = self.edition.title?.tmdbId else { return }
        
        self.isLoadingSeasons = true
        self.seasonsTask = Task { [weak self] in
            await self?.fetchNumberOfSeasons(tmdbId: tmdbId)
        }
    }
    
    private func fetchNumberOfSeasons(tmdbId: String) async {
        let details = await self.titleService.fetchTVDetails(tmdbId)
        
        guard !Task.isCancelled else { return }
        self.isLoadingSeasons = false
        
        guard let details else { return }
        
        if tmdbId == details.tmdbId, tmdbId == self.edition.title?.tmdbId {
            self.numberOfSeasons = details.seasonCount
            
            if case .specific(let seasons) = self.seasonScope, let seasonCount = details.seasonCount {
                self.seasonSelection = seasons.filter { (1...seasonCount).contains($0) }
            }
        }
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
    
    private func buildCopy() throws -> Copy {
        let copy = Copy(
            upc: self.edition.barcodes.upc,
            ean: self.edition.barcodes.ean,
            kind: self.edition.title?.kind.rawValue,
            tmdbId: self.edition.title?.tmdbId,
            ownedFormats: self.ownedFormats.map { $0.rawValue },
            edition: self.edition
        )
        
        if self.isTV {
            try copy.setSeasonScope(self.seasonScope)
        }
        
        return copy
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
