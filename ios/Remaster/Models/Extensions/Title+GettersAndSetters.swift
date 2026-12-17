//
//  Title+GettersAndSetters.swift
//  Remaster
//
//  Created by Cameron Slash on 12/17/26.
//

import Foundation

nonisolated extension Title {
    public func getSeasonScope() -> SeasonScope? {
        guard self.kind == Kind.tv.rawValue else { return nil }
        
        var combinedSeasons = Set<Int>()
        
        for copy in self.copies {
            let seasonScope = copy.getSeasonScope()
            if case .complete = seasonScope {
                return seasonScope
            } else if case .specific(let seasons) = seasonScope {
                combinedSeasons = combinedSeasons.union(seasons)
            }
        }
        
        return !combinedSeasons.isEmpty ? SeasonScope.specific(seasons: combinedSeasons) : nil
    }
}
