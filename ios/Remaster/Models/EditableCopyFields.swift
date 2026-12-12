//
//  EditableCopyFields.swift
//  Remaster
//
//  Created by Cameron Slash on 12/9/26.
//

import Foundation

public nonisolated struct EditableCopyFields: Codable {
    public var formats: EditableFormats?
    public var hdrFormats: EditableHDRFormats?
    public var packaging: EditablePackaging?
}

public nonisolated struct EditableFormats: Codable {
    public var userFormats: [DiscFormat]?
}

public nonisolated struct EditableHDRFormats: Codable {
    public var userHDRFormats: [HDRFormat]?
}

public nonisolated struct EditablePackaging: Codable {
    public var userPackaging: Packaging?
}

public nonisolated extension EditableCopyFields {
    var hasSomethingFilledIn: Bool {
        self.formats != nil || self.hdrFormats != nil || self.packaging != nil
    }
}
