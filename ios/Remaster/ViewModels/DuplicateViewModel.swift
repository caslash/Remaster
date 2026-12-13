//
//  DuplicateViewModel.swift
//  Remaster
//
//  Created by Cameron Slash on 12/5/26.
//

import FactoryKit
import Foundation
import Observation
import SwiftData
import UIKit

@Observable
public class DuplicateViewModel {
    @ObservationIgnored @Injected(\.libraryService) private var libraryService: any LibraryManaging
    @ObservationIgnored @Injected(\.posterService) private var posterService: any PosterStore
    
    private(set) var copies: [Copy] = []
    private(set) var edition: Edition?
    private(set) var posterImage: UIImage?
    public var ownedFormats: [DiscFormat.RawValue]? {
        self.copies.first?.effectiveFormats?.map({ $0.rawValue })
    }
    public var dateAdded: Date? {
        self.copies.first?.dateAdded
    }
    
    init(barcode: String?) {
        self.fetchCopiesWithBarcode(barcode)
    }
    
    public func fetchPoster() {
        Task {
            if let copy = self.copies.first, let title = copy.title {
                self.posterImage = await self.posterService.getPoster(persistentModelID: title.persistentModelID)
            }
        }
    }
    
    private func fetchCopiesWithBarcode(_ barcode: String?) {
        self.copies = (try? self.libraryService.findCopiesWithBarcode(barcode)) ?? []
        self.edition = self.copies.first?.getEdition()
    }
}
