//
//  FlagToggleable.swift
//  Remaster
//
//  Created by Cameron Slash on 12/8/26.
//

import Foundation

nonisolated public protocol ToggleFlag: CaseIterable, Hashable, Identifiable {
    associatedtype Root
    var keyPath: WritableKeyPath<Root, Bool?> { get }
    var title: String { get }
}

nonisolated public extension ToggleFlag {
    var id: Self { self }
}

nonisolated public protocol FlagToggleable {
    associatedtype Flag: ToggleFlag where Flag.Root == Self
    init()
}

nonisolated public extension FlagToggleable {
    var enabledFlags: Set<Flag> {
        get { Set(Flag.allCases.filter { self[keyPath: $0.keyPath] ?? false }) }
        set {
            for flag in Flag.allCases {
                self[keyPath: flag.keyPath] = newValue.contains(flag) ? true : nil
            }
        }
    }
}

nonisolated extension FlagToggleable where Flag: Sendable {
    static func selection(of value: Self?) -> Set<UnknownOr<Flag>> {
        guard let value else { return [.unknown] }

        let flags = value.enabledFlags
        if !flags.isEmpty { return Set(flags.map { .value($0) }) }

        let allFalse = Flag.allCases.allSatisfy { value[keyPath: $0.keyPath] == false }
        return allFalse ? [.none] : [.unknown]
    }
}

nonisolated public extension Optional where Wrapped: FlagToggleable {
    var enabledFlags: Set<Wrapped.Flag> {
        get { self?.enabledFlags ?? [] }
        set {
            if newValue.isEmpty {
                self = nil
            } else {
                var wrapped = self ?? Wrapped()
                wrapped.enabledFlags = newValue
                self = wrapped
            }
        }
    }
}
