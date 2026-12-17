//
//  Title+GettersAndSetters.swift
//  Remaster
//
//  Created by Cameron Slash on 12/17/26.
//

import Foundation
import OrderedCollections

nonisolated extension Title {
    public func getSeasonScope() -> SeasonScope? {
        guard self.kind == Kind.tv.rawValue else { return nil }
        
        var combinedSeasons = OrderedSet<Int>()
        
        for copy in self.copies {
            let seasonScope = copy.getSeasonScope()
            if case .complete = seasonScope {
                return seasonScope
            } else if case .specific(let seasons) = seasonScope {
                combinedSeasons.append(contentsOf: seasons)
            }
        }
        
        return !combinedSeasons.isEmpty ? SeasonScope.specific(seasons: combinedSeasons) : nil
    }
}
