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
    
    init(_ copy: Copy) {
        self.copy = copy
    }
}
