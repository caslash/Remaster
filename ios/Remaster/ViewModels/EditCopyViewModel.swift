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
    public var changedFormats: Bool {
        self.formats != Set(self.copy.ownedFormats?.compactMap(DiscFormat.init) ?? [])
    }
    
    public var hdrFormats: Set<HDRFormat>?
    public var changedHDRFormats: Bool {
        self.formats.contains(.uhd) && self.hdrFormats != self.edition?.hdr.map(Set.init)
    }
    
    public var packaging: Packaging?
    public var changedPackaging: Bool {
        Packaging.selection(of: self.packaging) != Packaging.selection(of: self.edition?.packaging)
    }
    
    public let edition: Edition?
    
    init(_ copy: Copy) {
        self.copy = copy
        self.edition = copy.getEdition()

        self.formats = copy.effectiveFormats.map(Set.init) ?? Set()
        self.hdrFormats = copy.effectiveHDRFormats.map(Set.init)
        self.packaging = copy.effectivePackaging
    }
    
    public func clearFormats() {
        self.formats = Set(self.copy.ownedFormats?.compactMap(DiscFormat.init) ?? [])
    }
    
    public func clearHDRFormats() {
        self.hdrFormats = self.edition?.hdr.map(Set.init)
    }
    
    public func clearPackaging() {
        self.packaging = self.edition?.packaging
    }
    
    public func saveCopy(onSuccess: @escaping () -> Void) {
        var edits = EditableCopyFields()
        
        if self.changedFormats {
            edits.formats = EditableFormats(userFormats: self.formats.sorted().reversed())
        }
        
        if self.changedHDRFormats {
            edits.hdrFormats = EditableHDRFormats(userHDRFormats: self.hdrFormats?.sorted())
        }
        
        if self.changedPackaging {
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
