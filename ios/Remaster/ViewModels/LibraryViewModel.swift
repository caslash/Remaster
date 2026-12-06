//
//  LibraryViewModel.swift
//  Remaster
//
//  Created by Cameron Slash on 11/23/26.
//

import FactoryKit
import Foundation
import Observation
import SwiftData

@Observable
public class LibraryViewModel {
    @ObservationIgnored @Injected(\.libraryService) private var libraryService: any LibraryManaging
    
    public var error: Error?
    
    init() { }
    
    func deleteCopy(_ copy: Copy) {
        do {
            try self.libraryService.deleteFromLibrary(copy)
        } catch {
            self.error = error
        }
    }
    
    func saveCopy(_ copy: Copy, saveType: SaveType) async {
        do {
            try await self.libraryService.addToLibrary(copy, forceDuplicate: false)
        } catch {
            self.error = error
        }
    }
}
