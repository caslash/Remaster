//
//  EditionTextTests.swift
//  RemasterTests
//
//  The Edition and Packaging rows' wording, shown on the confirm sheet, the
//  "Already in your library" page and the title page. Since RMSTR-75 (AC 9 and
//  10) they're separate rows: packaging (steelbook, slipcover, memorabilia) is
//  no longer part of the edition.
//  - EditionFlags.getText() lists the edition flags that are true. Every flag
//    an explicit false reads "Standard" (amended in RMSTR-75 AC 9); anything
//    else that names nothing reads "Unknown".
//  - Packaging.getText() lists the packaging that's true. Every packaging
//    field an explicit false reads "Standard case"; nothing known reads
//    "Unknown". An edition with no packaging at all has no Packaging to ask,
//    and the rows fall back to "Unknown" themselves (RMSTR-63), as
//    packagingRowText does here.
//
//  Editions are built from small JSON bodies so each case states exactly the
//  fields it depends on. Absent means unknown (backend/docs/edition-schema.md).
//

import Foundation
import Testing
@testable import Remaster

@Suite("Edition text")
struct EditionTextTests {

    // MARK: - Edition row

    @Test("The edition names its true flags, Standard when all are false, Unknown otherwise", arguments: [
        EditionCase("Every flag an explicit false is Standard",
                    flags: #"{ "limited": false, "collector": false, "special": false, "anniversary": false, "boxset": false }"#,
                    expected: "Standard"),
        EditionCase("Nothing known reads Unknown, not Standard",
                    flags: "{}", expected: "Unknown"),
        EditionCase("Standard needs every flag known, not just some",
                    flags: #"{ "limited": false, "collector": false }"#, expected: "Unknown"),
        EditionCase("A collector's edition with the other flags false is Collector's, not Standard",
                    flags: #"{ "limited": false, "collector": true, "special": false, "anniversary": false, "boxset": false }"#,
                    expected: "Collector's"),
        EditionCase("A true flag is named even when the others are unknown",
                    flags: #"{ "anniversary": true }"#, expected: "Anniversary"),
        EditionCase("Limited",
                    flags: #"{ "limited": true }"#, expected: "Limited"),
        EditionCase("Box set",
                    flags: #"{ "boxset": true }"#, expected: "Box set"),
        EditionCase("Special",
                    flags: #"{ "special": true }"#, expected: "Special"),
        EditionCase("Several true flags are all named, in a fixed order",
                    flags: #"{ "anniversary": true, "limited": true, "collector": true }"#,
                    expected: "Collector's, Limited, Anniversary"),
    ])
    func editionText(_ testCase: EditionCase) throws {
        let edition = try edition(packaging: #"{ "steelbook": true }"#, flags: testCase.flags)

        #expect(edition.editionFlags.getText() == testCase.expected)
    }

    @Test("A steelbook is packaging, not an edition")
    func steelbookIsNotAnEdition() throws {
        let edition = try edition(packaging: #"{ "steelbook": true }"#, flags: "{}")

        #expect(edition.editionFlags.getText() == "Unknown")
        #expect(packagingRowText(edition) == "Steelbook")
    }

    @Test("Black Panther, with every flag false, reads as a Standard edition")
    func explicitFalseFixtureIsStandard() throws {
        #expect(try Fixtures.decode(Fixtures.explicitFalse).editionFlags.getText() == "Standard")
    }

    @Test("A thin record with nothing about its edition reads Unknown")
    func thinRecordEditionIsUnknown() throws {
        #expect(try Fixtures.decode(Fixtures.minimal).editionFlags.getText() == "Unknown")
    }

    // MARK: - Packaging row

    @Test("Packaging names what's true, Standard case when all are false, Unknown otherwise", arguments: [
        PackagingCase("Every packaging field an explicit false is a Standard case",
                      packaging: #"{ "steelbook": false, "slipcover": false, "memorabilia": false }"#,
                      expected: "Standard case"),
        PackagingCase("No packaging object at all reads Unknown",
                      packaging: nil, expected: "Unknown"),
        PackagingCase("An empty packaging object reads Unknown",
                      packaging: "{}", expected: "Unknown"),
        PackagingCase("A standard case needs every field known, not just some",
                      packaging: #"{ "steelbook": false, "slipcover": false }"#, expected: "Unknown"),
        PackagingCase("A steelbook",
                      packaging: #"{ "steelbook": true }"#, expected: "Steelbook"),
        PackagingCase("A slipcover with the rest unknown",
                      packaging: #"{ "slipcover": true }"#, expected: "Slipcover"),
        PackagingCase("Memorabilia",
                      packaging: #"{ "memorabilia": true, "steelbook": false }"#, expected: "Memorabilia"),
        PackagingCase("Several are all named, in a fixed order",
                      packaging: #"{ "slipcover": true, "steelbook": true, "memorabilia": true }"#,
                      expected: "Steelbook, Memorabilia, Slipcover"),
    ])
    func packagingText(_ testCase: PackagingCase) throws {
        let edition = try edition(packaging: testCase.packaging, flags: "{}")

        #expect(packagingRowText(edition) == testCase.expected)
    }

    @Test("Black Panther's slipcover is named, and its false steelbook isn't")
    func explicitFalseFixturePackaging() throws {
        #expect(packagingRowText(try Fixtures.decode(Fixtures.explicitFalse)) == "Slipcover")
    }

    @Test("A thin record with nothing about packaging reads Unknown")
    func thinRecordPackagingIsUnknown() throws {
        #expect(packagingRowText(try Fixtures.decode(Fixtures.minimal)) == "Unknown")
    }

    /// The Packaging row's text, as the title page, the confirm sheet and the
    /// "Already in your library" page build it: an edition with no packaging
    /// reads "Unknown".
    private func packagingRowText(_ edition: Edition) -> String {
        edition.packaging?.getText() ?? "Unknown"
    }

    /// A normalized edition body with only packaging and flags set. A `nil`
    /// packaging leaves the key out, which the schema reads as unknown.
    private func edition(packaging: String?, flags: String) throws -> Edition {
        var fields: [String] = [
            #""id": "0000000000000""#,
            #""barcodes": { "upc": "000000000000" }"#,
            #""upcTitle": "Test Edition""#,
            #""editionFlags": \#(flags)"#,
            #""unmatchedTitle": true"#,
        ]
        if let packaging { fields.append(#""packaging": \#(packaging)"#) }
        return try Fixtures.decode("{ \(fields.joined(separator: ", ")) }")
    }
}

nonisolated struct EditionCase: Sendable, CustomTestStringConvertible {
    let name: String
    let flags: String
    let expected: String
    var testDescription: String { name }

    init(_ name: String, flags: String, expected: String) {
        self.name = name
        self.flags = flags
        self.expected = expected
    }
}

nonisolated struct PackagingCase: Sendable, CustomTestStringConvertible {
    let name: String
    let packaging: String?
    let expected: String
    var testDescription: String { name }

    init(_ name: String, packaging: String?, expected: String) {
        self.name = name
        self.packaging = packaging
        self.expected = expected
    }
}
