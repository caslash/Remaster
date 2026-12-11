//
//  Binding+Unknown.swift
//  Remaster
//
//  Created by Cameron Slash on 12/9/26.
//

import Foundation
import SwiftUI

nonisolated enum UnknownOr<Value: Hashable & Sendable>: Hashable, Sendable {
    case unknown
    case none
    case value(Value)
}

nonisolated extension Binding {
    func withUnknown<Element>() -> Binding<Set<UnknownOr<Element>>> where Value == Set<Element> {
        Binding<Set<UnknownOr<Element>>>(
            get: {
                wrappedValue.isEmpty ? [.unknown] : Set(wrappedValue.map { .value($0) })
            },
            set: { newValue in
                if newValue.contains(.unknown) && !wrappedValue.isEmpty {
                    wrappedValue = []
                } else {
                    wrappedValue = Set(newValue.compactMap {
                        if case .value(let element) = $0 { element } else { nil }
                    })
                }
            }
        )
    }
    
    func withUnknownAndNone<Element>() -> Binding<Set<UnknownOr<Element>>> where Value == Set<Element>? {
        let options: (Set<Element>?) -> Set<UnknownOr<Element>> = { value in
            guard let value else { return [.unknown] }
            return value.isEmpty ? [.none] : Set(value.map { .value($0) })
        }
        
        return Binding<Set<UnknownOr<Element>>>(
            get: { options(wrappedValue) },
            set: { newValue in
                let added = newValue.subtracting(options(wrappedValue))
                
                if added.contains(.unknown) {
                    wrappedValue = nil
                } else if added.contains(.none) {
                    wrappedValue = []
                } else {
                    let elements = newValue.compactMap {
                        if case .value(let element) = $0 { element } else { nil }
                    }
                    
                    wrappedValue = elements.isEmpty ? nil : Set(elements)
                }
            }
        )
    }
    
    func withUnknownAndNone<Wrapped: FlagToggleable>() -> Binding<Set<UnknownOr<Wrapped.Flag>>> where Value == Wrapped?, Wrapped.Flag: Sendable {
        let setting: (Set<Wrapped.Flag>) -> Wrapped = { flags in
            var wrapped = wrappedValue ?? Wrapped()
            for flag in Wrapped.Flag.allCases {
                wrapped[keyPath: flag.keyPath] = flags.contains(flag)
            }
            return wrapped
        }

        return Binding<Set<UnknownOr<Wrapped.Flag>>>(
            get: { Wrapped.selection(of: wrappedValue) },
            set: { newValue in
                let added = newValue.subtracting(Wrapped.selection(of: wrappedValue))

                if added.contains(.unknown) {
                    wrappedValue = nil
                } else if added.contains(.none) {
                    wrappedValue = setting([])
                } else {
                    let flags = Set(newValue.compactMap {
                        if case .value(let flag) = $0 { flag } else { nil }
                    })

                    wrappedValue = flags.isEmpty ? nil : setting(flags)
                }
            }
        )
    }
}
