//
//  OrderedSet+SeasonLabel.swift
//  Remaster
//
//  Created by Cameron Slash on 12/15/26.
//

import Foundation
import OrderedCollections

nonisolated extension OrderedSet<Int> {
    var rangeLabel: String {
        var runs: [ClosedRange<Int>] = []
        for value in sorted() {
            if let last = runs.last, value == last.upperBound + 1 {
                runs[runs.count - 1] = last.lowerBound...value
            } else {
                runs.append(value...value)
            }
        }

        return runs
            .map { $0.count == 1 ? "\($0.lowerBound)" : "\($0.lowerBound)-\($0.upperBound)" }
            .joined(separator: ", ")
    }
}
