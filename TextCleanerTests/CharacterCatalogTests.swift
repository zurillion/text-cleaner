import XCTest
@testable import TextCleaner

final class CharacterCatalogTests: XCTestCase {

    private func titles(_ sections: [CharacterSection]) -> [String] {
        sections.map(\.key)
    }

    func testNoSectionRepeatsAGlyph() {
        for section in CharacterCatalog.sections + EmojiCatalog.sections {
            let glyphs = section.entries.map(\.character)
            XCTAssertEqual(glyphs.count, Set(glyphs).count, "duplicates in \(section.key)")
        }
    }

    func testEmptySetIsTheEmptySetSign() {
        let set = CharacterCatalog.sections.first { $0.title == "Set Theory" }!
        XCTAssertTrue(set.entries.contains { $0.character == "∅" })
        XCTAssertFalse(set.entries.contains { $0.character == "⌀" })
    }

    func testSectionKeysAreUnique() {
        let keys = titles(CharacterCatalog.sections)
        XCTAssertEqual(keys.count, Set(keys).count)
    }

    func testHashSearchMatchesGroupNames() {
        let model = CharacterPickerModel(sections: CharacterCatalog.sections)
        model.query = "#music"
        XCTAssertEqual(model.filteredSections.map(\.title),
                       ["Notes", "Accidentals", "Clefs", "Barlines", "Fermata", "Dynamics"])
        // Whole sections, not filtered entries.
        let clefs = CharacterCatalog.sections.first { $0.title == "Clefs" }!
        XCTAssertEqual(model.filteredSections[2].entries.count, clefs.entries.count)
    }

    func testHashSearchMatchesSubsectionNames() {
        let model = CharacterPickerModel(sections: CharacterCatalog.sections)
        model.query = "#Clef"
        XCTAssertEqual(titles(model.filteredSections), ["Music/Clefs"])
        model.query = "#arrow"
        XCTAssertEqual(titles(model.filteredSections), ["Arrows"])
    }

    func testTagPrefersSubsectionTitleOverGroupName() {
        let model = CharacterPickerModel(sections: CharacterCatalog.sections)
        // The group "Super & Subscript" contains the word too, but the
        // subsection title wins.
        model.query = "#subscript"
        XCTAssertEqual(titles(model.filteredSections), ["Super & Subscript/Subscript"])
        model.query = "#superscript"
        XCTAssertEqual(titles(model.filteredSections), ["Super & Subscript/Superscript"])
        // A whole word of the group name selects the whole group, even when
        // a subsection title merely contains it.
        model.query = "#super"
        XCTAssertEqual(titles(model.filteredSections),
                       ["Super & Subscript/Superscript", "Super & Subscript/Subscript"])
        model.query = "#sub"
        XCTAssertEqual(titles(model.filteredSections), ["Super & Subscript/Subscript"])
        // A word only in the group name still selects the whole group.
        model.query = "#math"
        XCTAssertEqual(model.filteredSections.count, 10)
        // Repeating a tag is harmless.
        model.query = "#notes #notes"
        XCTAssertEqual(titles(model.filteredSections), ["Music/Notes"])
    }

    func testBareHashShowsEverything() {
        let model = CharacterPickerModel(sections: CharacterCatalog.sections)
        model.query = "#"
        XCTAssertEqual(model.filteredSections.count, CharacterCatalog.sections.count)
    }

    func testPlainSearchStillMatchesGlyphNamesAndKeepsGroups() {
        let model = CharacterPickerModel(sections: CharacterCatalog.sections)
        model.query = "clef"
        let sections = model.filteredSections
        XCTAssertEqual(titles(sections), ["Music/Clefs"])
        model.query = "music"  // Not a glyph name in the Greek block, etc.
        XCTAssertFalse(model.filteredSections.contains { $0.title == "Greek Alphabet" })
    }

    func testHashTagNarrowsAGlyphSearch() {
        let model = CharacterPickerModel(sections: CharacterCatalog.sections)
        model.query = "gamma"
        XCTAssertTrue(model.filteredSections.count > 1)  // Greek and the superscript/subscript blocks.

        model.query = "#greek gamma"
        XCTAssertEqual(titles(model.filteredSections), ["Greek Alphabet"])
        XCTAssertEqual(model.filteredSections[0].entries.map(\.character), ["Γ", "γ"])

        model.query = "gamma #script"
        XCTAssertEqual(titles(model.filteredSections),
                       ["Super & Subscript/Superscript", "Super & Subscript/Subscript"])
    }

    func testSeveralTagsMustAllMatch() {
        let model = CharacterPickerModel(sections: CharacterCatalog.sections)
        model.query = "#math #set"
        XCTAssertEqual(titles(model.filteredSections), ["Mathematics/Set Theory"])
    }

    func testParse() {
        let parsed = CharacterPickerModel.parse("  #Greek  Small Alpha # ")
        XCTAssertEqual(parsed.sectionTags, ["greek"])
        XCTAssertEqual(parsed.text, "small alpha")
    }

    func testMathematicsGroupHasNoGlyphInTwoSubsections() {
        let math = CharacterCatalog.sections.filter { $0.group == "Mathematics" }
        let glyphs = math.flatMap { $0.entries.map(\.character) }
        let repeated = Dictionary(grouping: glyphs, by: { $0 }).filter { $0.value.count > 1 }.keys
        XCTAssertEqual(Array(repeated), [])
    }

    func testCombiningAccentIsDrawnOnADottedCircle() {
        let arrow = CharacterEntry("\u{20D7}")
        XCTAssertEqual(arrow.display, "\u{25CC}\u{20D7}")
        XCTAssertEqual(CharacterEntry("∫").display, "∫")
    }

    func testNewGroupsAreReachableByTag() {
        let model = CharacterPickerModel(sections: CharacterCatalog.sections)
        let expected: [String: Int] = [
            "#typography": 4, "#numbers": 3, "#symbols": 5, "#ipa": 7,
            "#consonants": 3, "#keyboard": 1, "#currency": 1, "#units": 1,
        ]
        for (query, count) in expected {
            model.query = query
            XCTAssertEqual(model.filteredSections.count, count, query)
        }
        model.query = "#ipa fricative"
        XCTAssertTrue(model.filteredSections.allSatisfy { $0.group == "IPA" })
        XCTAssertTrue(model.visibleEntries.contains { $0.character == "ʃ" })
    }

    func testTieBarIsDrawnBetweenTwoCircles() {
        XCTAssertEqual(CharacterEntry("\u{0361}").display, "\u{25CC}\u{0361}\u{25CC}")
    }
}
