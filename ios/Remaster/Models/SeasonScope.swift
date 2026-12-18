//
//  SeasonScope.swift
//  Remaster
//
//  Created by Cameron Slash on 12/15/26.
//

import Foundation

public nonisolated enum SeasonScope: CaseIterable, Codable, Hashable, Sendable {
    case complete, specific(seasons: Set<Int>)
    
    public static var allCases: [SeasonScope] {
        [.complete, .specific(seasons: [])]
    }
    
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
    
    var selectionText: String {
        switch self {
        case .complete: return "Complete series"
        case .specific(let seasons): return seasons.isEmpty ? "Choose" : seasons.count == 1 ?
            "Season \(seasons.rangeLabel)" :
               "Seasons \(seasons.rangeLabel)"
        }
    }
    
    var tag: SeasonScope {
        if case .specific = self { .specific(seasons: []) } else { self }
    }
    
    var isSpecific: Bool {
        if case .specific = self { return true }
        return false
    }
    
    var accessibilityId: String {
        switch self {
        case .complete: return "complete"
        case .specific: return "specific"
        }
    }
    
    var seasons: Set<Int>? {
        switch self {
        case .complete: return nil
        case .specific(let seasons): return seasons
        }
    }
    
    func isSameChoice(as other: SeasonScope) -> Bool {
        switch (self, other) {
        case (.complete, .complete): true
        case let (.specific(lhs), .specific(rhs)): Set(lhs) == Set(rhs)
        default: false
        }
    }
    
    func doesSelectionOverlap(with other: Set<Int>) -> Bool {
        guard case .specific(let seasons) = self else { return true }
        return !seasons.intersection(other).isEmpty
    }
}

nonisolated extension SeasonScope {
    init?(upcTitle: String) {
        let title = upcTitle.replacing(Patterns.dash, with: "-")
        
        guard let list = title.firstMatch(of: Patterns.numberAfter)?.output.1
                ?? title.firstMatch(of: Patterns.ordinalBefore)?.output.1 else {
            guard title.contains(Patterns.completeSeries) else { return nil }
            self = .complete
            return
        }
        
        var numbers: Set<Int> = []
        var previous: Int?
        var isRange = false
        
        for match in list.matches(of: Patterns.token) {
            let token = match.output.lowercased()
            guard let value = NumberWords.values[token] ?? Int(token) else {
                isRange = true
                continue
            }
            
            guard value > 0 else { return nil }
            
            if isRange, let start = previous {
                guard start < value else { return nil }
                
                numbers.formUnion(start...value)
            } else {
                numbers.insert(value)
            }
            previous = value
            isRange = false
        }
        
        self = .specific(seasons: numbers)
    }
}

nonisolated private enum NumberWords {
    static let cardinals = withCompounds(
        ["one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten",
         "eleven", "twelve", "thirteen", "fourteen", "fifteen", "sixteen", "seventeen",
         "eighteen", "nineteen", "twenty"],
        thirty: "thirty"
    )
    static let ordinals = withCompounds(
        ["first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth", "ninth",
         "tenth", "eleventh", "twelfth", "thirteenth", "fourteenth", "fifteenth", "sixteenth",
         "seventeenth", "eighteenth", "nineteenth", "twentieth"],
        thirty: "thirtieth"
    )

    static let values: [String: Int] = Dictionary(
        uniqueKeysWithValues: [cardinals, ordinals].flatMap { words in
            words.enumerated().map { ($0.element, $0.offset + 1) }
        }
    )

    /// Extends a 1–20 list to 39: "twenty-one", …, "thirty", "thirty-one", …
    private static func withCompounds(_ words: [String], thirty: String) -> [String] {
        let units = words.prefix(9)
        return words + units.map { "twenty-\($0)" } + [thirty] + units.map { "thirty-\($0)" }
    }
}

nonisolated private enum Patterns {
    nonisolated(unsafe) static let dash = #/[\u{2010}-\u{2015}]/#

    /// "Season 8", "Seasons 1-3", "Series 4"
    nonisolated(unsafe) static let numberAfter = capturing(#"\b(?:seasons?|series)\s+(\#(list(of: cardinal)))"#)
    /// "Fourth Season", "First and Second Seasons", "Sixth and Final Season"
    nonisolated(unsafe) static let ordinalBefore = capturing(#"\b(\#(list(of: ordinal)))\#(andFinal)\s+(?:seasons?|series)\b"#)
    nonisolated(unsafe) static let completeSeries =
        #/\bcomplete\s+(?:(?:tv|television|original|animated)\s+)*series\b/#
            .ignoresCase().wordBoundaryKind(.simple)
    nonisolated(unsafe) static let token = try! Regex(
        #"\d+|\b(?:\#(anyOf(NumberWords.cardinals + NumberWords.ordinals)))\b|-|\b(?:to|through|thru)\b"#,
        as: Substring.self
    ).ignoresCase().wordBoundaryKind(.simple)

    private static let cardinal = #"(?:\d{1,2}|\#(anyOf(NumberWords.cardinals)))(?![A-Za-z\d]|[\s-]*dis[ck])"#
    private static let ordinal = #"(?:\d{1,2}(?:st|nd|rd|th)|\#(anyOf(NumberWords.ordinals)))\b"#
    private static let andFinal = #"(?:\s*,?\s*(?:\band|&)\s*final)?"#
    private static let joiner = #"\s*(?:,\s*(?:and|&)|,|&|\+|-|\band\b|\bto\b|\bthrough\b|\bthru\b)\s*"#

    private static func list(of number: String) -> String {
        #"\#(number)(?:\#(joiner)(?:seasons?\s+)?\#(number))*"#
    }

    /// Longest first, so "sixteen" isn't read as "six".
    private static func anyOf(_ words: [String]) -> String {
        words.sorted { $0.count > $1.count }.joined(separator: "|")
    }

    private static func capturing(_ pattern: String) -> Regex<(Substring, Substring)> {
        try! Regex(pattern, as: (Substring, Substring).self)
            .ignoresCase()
            .wordBoundaryKind(.simple)
    }
}
