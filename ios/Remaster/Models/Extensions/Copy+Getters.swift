//
//  Copy+Getters.swift
//  Remaster
//
//  Created by Cameron Slash on 12/11/26.
//

import Foundation
import OSLog

nonisolated extension Copy {
    private var editableWrapper: EditableCopyFields? { self.getEditableFields() }
    private var edition: Edition? { self.getEdition() }
    
    var effectiveFormats: [DiscFormat]? {
        if let editedFormats = editableWrapper?.formats {
            return editedFormats.userFormats
        }
        
        return self.ownedFormats?.compactMap(DiscFormat.init)
    }
    
    var wasFormatsEdited: Bool {
        self.editableWrapper?.formats != nil
    }
    
    var effectiveHDRFormats: [HDRFormat]? {
        if let editedHDRFormats = editableWrapper?.hdrFormats {
            return editedHDRFormats.userHDRFormats
        }
        
        return self.edition?.hdr
    }
    
    var wasHDRFormatsEdited: Bool {
        self.editableWrapper?.hdrFormats != nil
    }
    
    var effectivePackaging: Packaging? {
        if let editedPackaging = editableWrapper?.packaging {
            return editedPackaging.userPackaging
        }
        
        return self.edition?.packaging
    }
    
    var wasPackagingEdited: Bool {
        self.editableWrapper?.packaging != nil
    }
    
    public func getEdition() -> Edition? {
        guard let data = editionData else { return nil }
        
        let decoder = JSONDecoder()
        
        do {
            return try decoder.decode(Edition.self, from: data)
        } catch {
            Self.logger.error("Failed to decode saved Copy's edition: \(error)")
            return nil
        }
    }
    
    public func getEditableFields() -> EditableCopyFields? {
        guard let data = editableFieldsData else { return nil }
        
        let decoder = JSONDecoder()
        
        do {
            return try decoder.decode(EditableCopyFields.self, from: data)
        } catch {
            Self.logger.error("Failed to decode saved Copy's editable fields: \(error)")
            return nil
        }
    }
}
