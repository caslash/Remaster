//
//  EditCopyViewModel.swift
//  Remaster
//
//  Created by Cameron Slash on 12/8/26.
//

import FactoryKit
import Foundation
import Observation

@Observable
public class EditCopyViewModel {
    @ObservationIgnored @Injected(\.libraryService) private var libraryService: any LibraryManaging
    
    public let copy: Copy
    public var error: Error?
    
    public var formats: Set<DiscFormat>
    public var hdrFormats: Set<HDRFormat>?
    public var packaging: Packaging?
    
    public let edition: Edition?
    
    public var didEditPackaging: Bool {
        self.editedFields?.packaging != nil
    }
    
    private let editedFields: EditableCopyFields?
    
    init(_ copy: Copy) {
        self.copy = copy
        self.editedFields = copy.getEditableFields()
        
        let edition = copy.getEdition()
        
        self.edition = edition

        self.formats = copy.effectiveFormats.map(Set.init) ?? Set()
        self.hdrFormats = copy.effectiveHDRFormats.map(Set.init)
        self.packaging = copy.effectivePackaging
    }
    
    public func saveCopy(onSuccess: @escaping () -> Void) {
        var edits = EditableCopyFields()
        
        let sourceFormats = Set(self.copy.ownedFormats?.compactMap(DiscFormat.init) ?? [])
        if self.formats != sourceFormats {
            edits.formats = EditableFormats(userFormats: self.formats.sorted().reversed())
        }
        
        if self.formats.contains(.uhd), self.hdrFormats != self.edition?.hdr.map(Set.init) {
            edits.hdrFormats = EditableHDRFormats(userHDRFormats: self.hdrFormats?.sorted())
        }
        
        if Packaging.selection(of: self.packaging) != Packaging.selection(of: self.edition?.packaging) {
            edits.packaging = EditablePackaging(userPackaging: self.packaging)
        }
        
        do {
            let hasEdits = edits.formats != nil || edits.hdrFormats != nil || edits.packaging != nil
            self.copy.editableFieldsData = hasEdits ? try JSONEncoder().encode(edits) : nil
            try self.libraryService.save()
            onSuccess()
        } catch {
            self.error = error
        }
    }
    
    public func deleteCopy(onSuccess: @escaping () -> Void) {
        do {
            try self.libraryService.deleteFromLibrary(self.copy)
            onSuccess()
        } catch {
            self.error = error
        }
    }
}
