//
//  Copy+UnknownEdition.swift
//  Remaster
//
//  Created by Cameron Slash on 12/8/26.
//

import Foundation

nonisolated extension Copy {
    var wasAddedByTitleSearch: Bool {
        self.editionData == nil
    }
    
    var hasBarcode: Bool {
        self.upc != nil || self.ean != nil
    }
}
