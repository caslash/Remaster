//
//  ConfirmTitleSearchView.swift
//  Remaster
//
//  Created by Cameron Slash on 11/29/26.
//

import FactoryKit
import Foundation
import Observation
import OrderedCollections
import Vision

@Observable
public class ConfirmTitleSearchViewModel {
    @ObservationIgnored @Injected(\.libraryService) private var libraryService: any LibraryManaging
    @ObservationIgnored @Injected(\.titleService) private var titleService: any TitleServicing
    @ObservationIgnored private var seasonsTask: Task<Void, Never>?
    
    public var title: TMDBTitle
    public var ownedFormats: Set<DiscFormat> = []
    
    public var libraryError: LibraryError?
    public var isDuplicate: Bool = false
    public var error: any Error?
    public var isSaving: Bool = false
    public var savedCopy: Copy?
    public var updatedCopy: Copy?
    
    public var numberOfSeasons: Int?
    public var seasonScope: SeasonScope?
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
    
    public var isAddDisabled: Bool {
        self.ownedFormats.isEmpty ||
        self.isSaving ||
        self.title.kind == .tv && (self.seasonScope.map { $0.isSpecific && self.seasonSelection.isEmpty } ?? true)
    }
    
    public var barcode: String?
    private var shape: VNBarcodeSymbology?
    
    init(title: TMDBTitle, barcode: String?, shape: VNBarcodeSymbology?) {
        self.title = title
        self.barcode = barcode
        self.shape = shape
    }
    
    deinit {
        seasonsTask?.cancel()
    }
    
    public func loadNumberOfSeasons() {
        self.seasonsTask?.cancel()
        self.seasonsTask = nil
        self.isLoadingSeasons = false
        
        guard self.title.kind == .tv else { return }
        
        let tmdbId = self.title.tmdbId
        self.isLoadingSeasons = true
        self.seasonsTask = Task { [weak self] in
            await self?.fetchNumberOfSeasons(tmdbId: tmdbId)
        }
    }
    
    public func saveToLibrary(isRetry: Bool = false) {
        self.isSaving = true
        
        Task {
            let copy = Copy(
                title: title,
                ownedFormats: self.ownedFormats.map { $0.rawValue },
                barcode: barcode,
                symbology: shape,
                seasonScope: self.seasonScope
            )
            
            var failure: Error?
            
            do {
                try await self.libraryService.addToLibrary(copy, forceDuplicate: isRetry)
            } catch {
                failure = error
            }
            
            if failure == nil {
                self.savedCopy = copy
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
    
    private func fetchNumberOfSeasons(tmdbId: String) async {
        let details = await self.titleService.fetchTVDetails(tmdbId)
        
        guard !Task.isCancelled else { return }
        self.isLoadingSeasons = false
        
        guard let details else { return }
        
        if tmdbId == details.tmdbId, tmdbId == self.title.tmdbId {
            self.numberOfSeasons = details.seasonCount
            
            if case .specific(let seasons) = self.seasonScope, let seasonCount = details.seasonCount {
                self.seasonSelection = seasons.filter { (1...seasonCount).contains($0) }
            }
        }
    }
}
