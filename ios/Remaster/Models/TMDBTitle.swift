//
//  TMDBTitle.swift
//  Remaster
//
//  Created by Cameron Slash on 11/8/26.
//

import Foundation

public nonisolated struct TMDBTitle: Codable, Hashable, Identifiable {
    public var id: String { "\(kind)\(tmdbId)" }
    var tmdbId: String
    var kind: Kind
    var name: String
    var year: Int?
    var imdbId: String?
    var posterURL: URL?
}
