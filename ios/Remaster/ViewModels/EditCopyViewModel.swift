//
//  EditCopyViewModel.swift
//  Remaster
//
//  Created by Cameron Slash on 12/8/26.
//

import FactoryKit
import Foundation
import Observation

@Observable
public class EditCopyViewModel {
    @ObservationIgnored @Injected(\.libraryService) private var libraryService: any LibraryManaging
    
    public var copy: Copy
    public var error: Error?
    
    init(_ copy: Copy) {
        self.copy = copy
    }
    
    public func deleteCopy(onSuccess: @escaping () -> Void) {
        do {
            try self.libraryService.deleteFromLibrary(self.copy)
            onSuccess()
        } catch {
            self.error = error
        }
    }
}
