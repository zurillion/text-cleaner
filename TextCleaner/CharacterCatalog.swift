import Foundation

/// One pick-able glyph plus an optional human description shown in the
/// picker's header bar when the entry is selected or hovered.
struct CharacterEntry: Hashable, Identifiable {
    let id = UUID()
    let character: String
    let description: String?

    init(_ character: String, _ description: String? = nil) {
        self.character = character
        self.description = description
    }
}

/// A titled run of glyphs. Sections that share a `group` are drawn as
/// subsections under one group header ("Music" › "Clefs", …); a section
/// with no group stands on its own. The catalog stays a flat list of
/// sections, so keyboard navigation and flat indices are unaffected.
struct CharacterSection: Identifiable {
    let id = UUID()
    let title: String
    let group: String?
    let entries: [CharacterEntry]

    init(title: String, group: String? = nil, entries: [CharacterEntry]) {
        self.title = title
        self.group = group
        self.entries = entries
    }

    /// Stable identity for SwiftUI lists (the UUID changes whenever a
    /// filtered copy is made).
    var key: String { (group.map { $0 + "/" } ?? "") + title }
}

/// Built-in catalog of glyphs shown by the Unicode picker. The picker
/// flattens these into one long sequence for keyboard navigation but
/// keeps the section break visible in the layout. Entries marked with a
/// description show that text in the header bar when selected.
enum CharacterCatalog {
    /// Looks up the first catalog entry whose character matches. Used to
    /// hydrate the Recent section: we only persist the character itself
    /// in UserDefaults, then on each picker open we re-attach the
    /// matching catalog's description so the header still labels it
    /// nicely. The catalog parameter lets the same logic serve the
    /// Unicode picker (against `CharacterCatalog.sections`) and the
    /// emoji picker (against `EmojiCatalog.sections`). If the character
    /// isn't in the catalog (e.g. an old recent for a glyph that was
    /// removed), returns a plain entry without a description rather
    /// than dropping it entirely.
    static func entry(for character: String, in catalog: [CharacterSection]) -> CharacterEntry {
        for section in catalog {
            if let match = section.entries.first(where: { $0.character == character }) {
                return CharacterEntry(match.character, match.description)
            }
        }
        return CharacterEntry(character)
    }

    static let sections: [CharacterSection] = [
        CharacterSection(title: "Greek Alphabet", entries: greek),
        CharacterSection(title: "Superscript", group: "Super & Subscript", entries: superscript),
        CharacterSection(title: "Subscript",   group: "Super & Subscript", entries: subscriptEntries),
        CharacterSection(title: "Symbols",          group: mathGroup, entries: math),
        CharacterSection(title: "Marks",            group: mathGroup, entries: marks),
        CharacterSection(title: "Differential Calculus", group: mathGroup, entries: calculus),
        CharacterSection(title: "Set Theory",       group: mathGroup, entries: setTheory),
        CharacterSection(title: "Logic",            group: mathGroup, entries: logic),
        CharacterSection(title: "Letters",          group: mathGroup, entries: mathLetters),
        CharacterSection(title: "Arrows", entries: arrows),
        // Music goes last so the well-supported sections above are
        // never pushed off-screen by a long musical block.
        CharacterSection(title: "Notes",       group: musicGroup, entries: musicNotes),
        CharacterSection(title: "Accidentals", group: musicGroup, entries: musicAccidentals),
        CharacterSection(title: "Clefs",       group: musicGroup, entries: musicClefs),
        CharacterSection(title: "Barlines",    group: musicGroup, entries: musicBarlines),
        CharacterSection(title: "Fermata",     group: musicGroup, entries: musicFermata),
        CharacterSection(title: "Dynamics",    group: musicGroup, entries: musicDynamics),
    ]

    private static let mathGroup = "Mathematics"
    private static let musicGroup = "Music"

    private static func flat(_ string: String) -> [CharacterEntry] {
        string
            .filter { !$0.isWhitespace }
            .map { CharacterEntry(String($0)) }
    }

    /// Drops repeated glyphs, keeping the first occurrence, so a curated
    /// lead-in row can repeat glyphs from the full Unicode blocks below it.
    private static func unique(_ entries: [CharacterEntry]) -> [CharacterEntry] {
        var seen = Set<String>()
        return entries.filter { seen.insert($0.character).inserted }
    }

    // MARK: - Greek

    private static let greek: [CharacterEntry] =
        flat("ΑΒΓΔΕΖΗΘΙΚΛΜΝΞΟΠΡΣΤΥΦΧΨΩ") +
        flat("αβγδεζηθικλμνξοπρστυφχψω")

    // MARK: - Superscript / Subscript

    private static let superscript: [CharacterEntry] =
        flat("⁰¹²³⁴⁵⁶⁷⁸⁹⁺⁻⁼⁽⁾ⁱⁿªºⱽ") +
        flat("ᴬᴭᴮᴯᴰᴱᴲᴳᴴᴵᴶᴷᴸᴹᴺᴻᴼᴽᴾᴿᵀᵁᵂᵃᵄᵅᵆᵇᵈᵉᵊᵋᵌᵍᵏᵐᵑᵒᵓᵖᵗᵘᵚᵛ") +
        flat("ᵝᵞᵟᶿᵠᵡ") +
        flat("ᶛᶜᶝᶞᶟᶠᶡᶢᶣᶤᶥᶦᶧᶨᶩᶪᶫᶬᶭᶮᶯᶰᶱᶲᶳᶴᶵᶶᶷᶸᶹᶺᶻᶼᶽᶾ") +
        flat("ʰʱʲʳʴʵʶʷʸˡˢˣˀˁˠˤ") +
        flat("ꜝꜞ")

    private static let subscriptEntries: [CharacterEntry] =
        flat("₀₁₂₃₄₅₆₇₈₉₊₋₌₍₎") +
        flat("ₐₑₒₓₔⱼᵢᵣᵤᵥᵦᵧᵨᵩᵪₕₖₗₘₙₚₛₜ")

    // MARK: - Marks

    private static let marks: [CharacterEntry] = [
        CharacterEntry("‖", "double vertical line"),
        CharacterEntry("′", "prime"),
        CharacterEntry("″", "double prime"),
        CharacterEntry("‴", "triple prime"),
    ]

    // MARK: - Music
    //
    // Split into one sub-section per glyph family so the popup header
    // ("Music – Notes", "Music – Clefs", …) makes the context obvious.
    // The five groups whose U+1D100 glyphs the system font doesn't
    // ship (time signatures, breath / caesura / segno / coda, note
    // heads, rests, arpeggiato) are deliberately omitted — they'd
    // render as missing-glyph boxes.

    private static let musicNotes: [CharacterEntry] = [
        CharacterEntry("♩", "quarter note"),
        CharacterEntry("♪", "eighth note"),
        CharacterEntry("♫", "beamed eighth notes"),
        CharacterEntry("♬", "beamed sixteenth notes"),
    ]

    private static let musicAccidentals: [CharacterEntry] = [
        CharacterEntry("♭", "flat"),
        CharacterEntry("♮", "natural"),
        CharacterEntry("♯", "sharp"),
        CharacterEntry("𝄪", "double sharp"),
        CharacterEntry("𝄫", "double flat"),
    ]

    private static let musicClefs: [CharacterEntry] = [
        CharacterEntry("𝄞", "treble clef g clef"),
        CharacterEntry("𝄡", "alto clef c clef"),
        CharacterEntry("𝄢", "bass clef f clef"),
    ]

    private static let musicBarlines: [CharacterEntry] = [
        CharacterEntry("𝄀", "single barline"),
        CharacterEntry("𝄁", "double barline"),
        CharacterEntry("𝄂", "final barline"),
        CharacterEntry("𝄃", "reverse final barline"),
        CharacterEntry("𝄄", "dashed barline"),
        CharacterEntry("𝄅", "short barline"),
        CharacterEntry("𝄆", "left repeat begin"),
        CharacterEntry("𝄇", "right repeat end"),
    ]

    private static let musicFermata: [CharacterEntry] = [
        CharacterEntry("𝄐", "fermata above"),
        CharacterEntry("𝄑", "fermata below"),
    ]

    private static let musicDynamics: [CharacterEntry] = [
        CharacterEntry("𝆏", "piano dynamic soft"),
        CharacterEntry("𝆐", "mezzo dynamic"),
        CharacterEntry("𝆑", "forte dynamic loud"),
        CharacterEntry("𝆒", "crescendo hairpin"),
        CharacterEntry("𝆓", "decrescendo diminuendo hairpin"),
    ]

    // MARK: - Math

    private static let math: [CharacterEntry] =
        flat("±∓≠≤≥√∛∜∞") +
        flat("⊕⊗⨁⨂") +
        flat("⟦⟧⟨⟩⟪⟫⟬⟭⟮⟯")

    private static let calculus: [CharacterEntry] = [
        CharacterEntry("∂", "partial derivative"),
        CharacterEntry("∆", "delta / Laplacian"),
        CharacterEntry("∇", "nabla / del"),
        CharacterEntry("∑", "sum"),
        CharacterEntry("⅀", "double-struck sum"),
        CharacterEntry("∏", "product"),
        CharacterEntry("∫", "integral"),
        CharacterEntry("∬", "double integral"),
        CharacterEntry("∭", "triple integral"),
        CharacterEntry("∮", "contour integral"),
        CharacterEntry("∯", "surface integral"),
        CharacterEntry("∰", "volume integral"),
    ]

    private static let setTheory: [CharacterEntry] = [
        CharacterEntry("∅", "empty set"),
        CharacterEntry("∈", "element of"),
        CharacterEntry("∉", "not element of"),
        CharacterEntry("∋", "contains"),
        CharacterEntry("∌", "does not contain"),
        CharacterEntry("∩", "intersection"),
        CharacterEntry("∪", "union"),
        CharacterEntry("⊂", "subset"),
        CharacterEntry("⊃", "superset"),
        CharacterEntry("⊄", "not a subset"),
        CharacterEntry("⊅", "not a superset"),
        CharacterEntry("⊆", "subset or equal"),
        CharacterEntry("⊇", "superset or equal"),
        CharacterEntry("⊈", "not subset or equal"),
        CharacterEntry("⊉", "not superset or equal"),
        CharacterEntry("⊊", "proper subset"),
        CharacterEntry("⊋", "proper superset"),
        CharacterEntry("⨆", "big disjoint union"),
        CharacterEntry("⨅", "big meet"),
    ]

    private static let logic: [CharacterEntry] = [
        CharacterEntry("¬", "not"),
        CharacterEntry("∧", "and"),
        CharacterEntry("∨", "or"),
        CharacterEntry("∀", "for all"),
        CharacterEntry("∃", "exists"),
        CharacterEntry("∄", "does not exist"),
        CharacterEntry("⊻", "xor"),
        CharacterEntry("⊼", "nand"),
        CharacterEntry("⊽", "nor"),
        CharacterEntry("⊙", "xnor"),
        CharacterEntry("⇒", "implies"),
        CharacterEntry("→", "right arrow / implies"),
        CharacterEntry("⇔", "if and only if"),
        CharacterEntry("↔", "left right arrow / iff"),
        CharacterEntry("↮", "not iff"),
        CharacterEntry("≡", "equivalent"),
        CharacterEntry("≢", "not equivalent"),
        CharacterEntry("≔", "is defined as"),
        CharacterEntry("≝", "equal by definition"),
        CharacterEntry("≜", "equal by definition"),
        CharacterEntry("∴", "therefore"),
        CharacterEntry("∵", "because"),
        CharacterEntry("□", "necessity"),
        CharacterEntry("◇", "possibility"),
    ]

    // MARK: - Math letters

    private static let mathLetters: [CharacterEntry] =
        flat("ℵ") +
        flat("ℬℰℱℋℏℒℓℳ℘ℛℜ№") +
        flat("𝕬𝕭𝕮𝕯𝕰𝕱𝕲𝕳𝕴𝕵𝕶𝕷𝕸𝕹𝕺𝕻𝕼𝕽𝕾𝕿𝖀𝖁𝖂𝖃𝖄𝖅") +
        flat("𝖆𝖇𝖈𝖉𝖊𝖋𝖌𝖍𝖎𝖏𝖐𝖑𝖒𝖓𝖔𝖕𝖖𝖗𝖘𝖙𝖚𝖛𝖜𝖝𝖞𝖟") +
        flat("𝟘𝟙𝟚𝟛𝟜𝟝𝟞𝟟𝟠𝟡") +
        flat("𝔸𝔹ℂ𝔻𝔼𝔽𝔾ℍ𝕀𝕁𝕂𝕃𝕄ℕ𝕆ℙℚℝ𝕊𝕋𝕌𝕍𝕎𝕏𝕐ℤ") +
        flat("𝕒𝕓𝕔𝕕𝕖𝕗𝕘𝕙𝕚𝕛𝕜𝕝𝕞𝕟𝕠𝕡𝕢𝕣𝕤𝕥𝕦𝕧𝕨𝕩𝕪𝕫")

    // MARK: - Arrows

    private static let arrows: [CharacterEntry] = unique(
        flat("↖↑↗←→↙↓↘") +
        flat("⬉⬆⬈⬅➡⬋⬇⬊") +
        flat("⇐⇑⇒⇓⇖⇗⇘⇙") +
        flat("⬁⬀⬂⬃⇦⇨⇧⇩") +
        flat("￩￪￫￬") +
        flat("←↑→↓↔↕↖↗↘↙↚↛↜↝↞↟") +
        flat("↠↡↢↣↤↥↦↧↨↩↪↫↬↭↮↯") +
        flat("↰↱↲↳↴↵↶↷↸↹↺↻↼↽↾↿") +
        flat("⇀⇁⇂⇃⇄⇅⇆⇇⇈⇉⇊⇋⇌⇍⇎⇏") +
        flat("⇐⇑⇒⇓⇔⇕⇖⇗⇘⇙⇚⇛⇜⇝⇞⇟") +
        flat("⇠⇡⇢⇣⇤⇥⇦⇧⇨⇩⇪⇫⇬⇭⇮⇯") +
        flat("⇰⇱⇲⇳⇴⇵⇶⇷⇸⇹⇺⇻⇼⇽⇾⇿") +
        flat("⟰⟱⟲⟳⟴⟵⟶⟷⟸⟹⟺⟻⟼⟽⟾⟿") +
        flat("⤀⤁⤂⤃⤄⤅⤆⤇⤈⤉⤊⤋⤌⤍⤎⤏") +
        flat("⤐⤑⤒⤓⤔⤕⤖⤗⤘⤙⤚⤛⤜⤝⤞⤟") +
        flat("⤠⤡⤢⤣⤤⤥⤦⤧⤨⤩⤪⤫⤬⤭⤮⤯") +
        flat("⤰⤱⤲⤳⤴⤵⤶⤷⤸⤹⤺⤻⤼⤽⤾⤿") +
        flat("⥀⥁⥂⥃⥄⥅⥆⥇⥈⥉⥊⥋⥌⥍⥎⥏") +
        flat("⥐⥑⥒⥓⥔⥕⥖⥗⥘⥙⥚⥛⥜⥝⥞⥟") +
        flat("⥠⥡⥢⥣⥤⥥⥦⥧⥨⥩⥪⥫⥬⥭⥮⥯") +
        flat("⥰⥱⥲⥳⥴⥵⥶⥷⥸⥹⥺⥻⥼⥽⥾⥿") +
        flat("⬀⬁⬂⬃⬄⬅⬆⬇⬈⬉⬊⬋⬌⬍⬎⬏⬐⬑") +
        flat("⮐⮑⮕")
    )
}
