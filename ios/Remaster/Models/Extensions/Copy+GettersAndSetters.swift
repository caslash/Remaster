//
//  Copy+GettersAndSetters.swift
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
    
    public func setEditableFields(_ editableFields: EditableCopyFields?) throws {
        guard editableFields != nil else {
            self.editableFieldsData = nil
            return
        }
        
        let encoder = JSONEncoder()
        
        do {
            self.editableFieldsData = try encoder.encode(editableFields)
        } catch {
            Self.logger.error("Failed to encode editable fields to Copy: \(error)")
            throw error
        }
    }
    
    public func getSeasonScope() -> SeasonScope? {
        guard let data = seasonScopeData else { return nil }
        
        let decoder = JSONDecoder()
        
        do {
            return try decoder.decode(SeasonScope.self, from: data)
        } catch {
            Self.logger.error("Failed to decode saved Copy's season scope: \(error)")
            return nil
        }
    }
    
    public func setSeasonScope(_ scope: SeasonScope?) throws {
        guard scope != nil else {
            self.seasonScopeData = nil
            return
        }
        
        let encoder = JSONEncoder()
        
        do {
            self.seasonScopeData = try encoder.encode(scope)
        } catch {
            Self.logger.error("Failed to encode season scope to Copy: \(error)")
            throw error
        }
    }
}
