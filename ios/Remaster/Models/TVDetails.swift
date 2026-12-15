//
//  TVDetails.swift
//  Remaster
//
//  Created by Cameron Slash on 12/14/26.
//

import Foundation

public struct TVDetails: Codable {
    var tmdbId: String
    var kind: Kind
    var seasonCount: Int?
}
