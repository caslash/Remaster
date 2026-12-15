//
//  ShowSeasonType.swift
//  Remaster
//
//  Created by Cameron Slash on 12/15/26.
//

import Foundation

public enum ShowSeasonType: CaseIterable {
    case complete, specific
    
    var displayName: String {
        switch self {
        case .complete: return "Complete series"
        case .specific: return "Specific seasons"
        }
    }
    
    var displaySubtext: String {
        switch self {
        case .complete: return "Every season of the show"
        case .specific: return "Pick the seasons in this case"
        }
    }
}
