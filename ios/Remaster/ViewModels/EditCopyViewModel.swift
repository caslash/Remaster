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
    
    public var copy: Copy
    public var error: Error?
    
    public var formats: Set<DiscFormat>
    public var hdrFormats: Set<HDRFormat>?
    public var packaging: Packaging?
    
    private let edition: Edition?
    
//    init(_ copy: Copy) {
//        self.copy = copy
//        
//        let edition = copy.getEdition()
//        let editableFields = copy.getEditableFields()
//        
//        self.edition = edition
//        
//        self.formats = editableFields?.formats?.userFormats.map(Set.init) ?? Set(copy.ownedFormats?.compactMap(DiscFormat.init) ?? [])
//        self.hdrFormats = editableFields?.hdrFormats?.userHDRFormats.map(Set.init) ?? edition?.hdr.map(Set.init)
//        self.packaging = editableFields?.packaging?.userPackaging ?? edition?.packaging
//    }
    
    init(_ copy: Copy) {
        self.copy = copy
        
        let edition = copy.getEdition()
        let edits = copy.getEditableFields()
        
        self.edition = edition
        
        self.formats = if let userFormats = edits?.formats?.userFormats {
            Set(userFormats)
        } else {
            Set(copy.ownedFormats?.compactMap(DiscFormat.init) ?? [])
        }
        
        self.hdrFormats = if let hdrEdit = edits?.hdrFormats {
            hdrEdit.userHDRFormats.map(Set.init)
        } else {
            edition?.hdr.map(Set.init)
        }
        
        self.packaging = if let packagingEdit = edits?.packaging {
            packagingEdit.userPackaging
        } else {
            edition?.packaging
        }
    }
    
    public func saveCopy(onSuccess: @escaping () -> Void) {
        var edits = EditableCopyFields()
        
        let sourceFormats = Set(self.copy.ownedFormats?.compactMap(DiscFormat.init) ?? [])
        if self.formats != sourceFormats {
            edits.formats = EditableFormats(userFormats: self.formats.sorted())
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
