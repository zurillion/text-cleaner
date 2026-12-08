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

    /// What the grid draws. A lone combining mark (a math accent such as
    /// U+20D7) is shown on a dotted circle so it is visible; the inserted
    /// text is still `character` alone.
    var display: String {
        guard let first = character.unicodeScalars.first,
              first.properties.generalCategory == .nonspacingMark else {
            return character
        }
        // Double marks (tie bars, U+035C–U+0362) span two base letters.
        let spansTwo = (0x035C...0x0362).contains(first.value)
        return "\u{25CC}" + character + (spansTwo ? "\u{25CC}" : "")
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
        CharacterSection(title: "Operators",  group: mathGroup, entries: mathOperators),
        CharacterSection(title: "Relations",  group: mathGroup, entries: mathRelations),
        CharacterSection(title: "Brackets",   group: mathGroup, entries: mathBrackets),
        CharacterSection(title: "Geometry",   group: mathGroup, entries: mathGeometry),
        CharacterSection(title: "Fractions",  group: mathGroup, entries: mathFractions),
        CharacterSection(title: "Primes & Accents", group: mathGroup, entries: mathMarks),
        CharacterSection(title: "Calculus",   group: mathGroup, entries: calculus),
        CharacterSection(title: "Set Theory", group: mathGroup, entries: setTheory),
        CharacterSection(title: "Logic",      group: mathGroup, entries: logic),
        CharacterSection(title: "Letters",    group: mathGroup, entries: mathLetters),
        CharacterSection(title: "Arrows", entries: arrows),
        CharacterSection(title: "Keyboard", entries: keyboard),
        CharacterSection(title: "Punctuation", group: typographyGroup, entries: typoPunctuation),
        CharacterSection(title: "Quotes", group: typographyGroup, entries: typoQuotes),
        CharacterSection(title: "Reference Marks", group: typographyGroup, entries: typoReference),
        CharacterSection(title: "Legal & Trade", group: typographyGroup, entries: typoLegal),
        CharacterSection(title: "Currency", entries: currency),
        CharacterSection(title: "Units", entries: units),
        CharacterSection(title: "Roman Numerals", group: numbersGroup, entries: romanNumerals),
        CharacterSection(title: "Circled", group: numbersGroup, entries: circledNumbers),
        CharacterSection(title: "Parenthesized & Dotted", group: numbersGroup, entries: enclosedNumbers),
        CharacterSection(title: "Checks & Crosses", group: symbolsGroup, entries: checks),
        CharacterSection(title: "Stars & Asterisks", group: symbolsGroup, entries: stars),
        CharacterSection(title: "Shapes & Bullets", group: symbolsGroup, entries: shapes),
        CharacterSection(title: "Cards & Games", group: symbolsGroup, entries: games),
        CharacterSection(title: "Miscellaneous", group: symbolsGroup, entries: misc),
        CharacterSection(title: "Vowels", group: ipaGroup, entries: ipaVowels),
        CharacterSection(title: "Pulmonic Consonants", group: ipaGroup, entries: ipaPulmonic),
        CharacterSection(title: "Non-Pulmonic Consonants", group: ipaGroup, entries: ipaNonPulmonic),
        CharacterSection(title: "Other Consonants", group: ipaGroup, entries: ipaOther),
        CharacterSection(title: "Suprasegmentals", group: ipaGroup, entries: ipaSuprasegmentals),
        CharacterSection(title: "Tones", group: ipaGroup, entries: ipaTones),
        CharacterSection(title: "Diacritics", group: ipaGroup, entries: ipaDiacritics),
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
    private static let typographyGroup = "Typography"
    private static let numbersGroup = "Numbers"
    private static let symbolsGroup = "Symbols"
    private static let ipaGroup = "IPA"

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
        flat("αβγδεζηθικλμνξοπρσςτυφχψω")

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

    // MARK: - Mathematics

    private static let mathOperators: [CharacterEntry] = [
        CharacterEntry("+", "plus"),
        CharacterEntry("−", "minus sign (not a hyphen)"),
        CharacterEntry("×", "times multiplication"),
        CharacterEntry("÷", "division"),
        CharacterEntry("±", "plus or minus"),
        CharacterEntry("∓", "minus or plus"),
        CharacterEntry("⋅", "dot product multiplication"),
        CharacterEntry("∘", "composition ring operator"),
        CharacterEntry("∗", "asterisk convolution"),
        CharacterEntry("⋆", "star operator"),
        CharacterEntry("√", "square root"),
        CharacterEntry("∛", "cube root"),
        CharacterEntry("∜", "fourth root"),
        CharacterEntry("∞", "infinity"),
        CharacterEntry("⊕", "circled plus direct sum xor"),
        CharacterEntry("⊖", "circled minus"),
        CharacterEntry("⊗", "circled times tensor product"),
        CharacterEntry("⊘", "circled division slash"),
        CharacterEntry("⊙", "circled dot Hadamard product"),
        CharacterEntry("⊞", "squared plus"),
        CharacterEntry("⊟", "squared minus"),
        CharacterEntry("⊠", "squared times"),
        CharacterEntry("⊡", "squared dot"),
        CharacterEntry("⨁", "big direct sum"),
        CharacterEntry("⨂", "big tensor product"),
        CharacterEntry("∎", "end of proof QED"),
    ]

    private static let mathRelations: [CharacterEntry] = [
        CharacterEntry("≠", "not equal"),
        CharacterEntry("≈", "almost equal approximately"),
        CharacterEntry("≉", "not almost equal"),
        CharacterEntry("≃", "asymptotically equal"),
        CharacterEntry("≅", "congruent isomorphic"),
        CharacterEntry("∼", "similar tilde operator"),
        CharacterEntry("≁", "not similar"),
        CharacterEntry("≍", "equivalent to asymptotic"),
        CharacterEntry("∝", "proportional to"),
        CharacterEntry("≐", "approaches the limit"),
        CharacterEntry("≟", "questioned equal"),
        CharacterEntry("≔", "colon equals is defined as"),
        CharacterEntry("≝", "equal by definition"),
        CharacterEntry("≜", "delta equal by definition"),
        CharacterEntry("≤", "less than or equal"),
        CharacterEntry("≥", "greater than or equal"),
        CharacterEntry("⩽", "less than or slanted equal"),
        CharacterEntry("⩾", "greater than or slanted equal"),
        CharacterEntry("≪", "much less than"),
        CharacterEntry("≫", "much greater than"),
        CharacterEntry("≲", "less than or equivalent"),
        CharacterEntry("≳", "greater than or equivalent"),
        CharacterEntry("≺", "precedes"),
        CharacterEntry("≻", "succeeds"),
        CharacterEntry("≼", "precedes or equal"),
        CharacterEntry("≽", "succeeds or equal"),
        CharacterEntry("∣", "divides"),
        CharacterEntry("∤", "does not divide"),
    ]

    private static let mathBrackets: [CharacterEntry] = [
        CharacterEntry("⌈", "left ceiling"),
        CharacterEntry("⌉", "right ceiling"),
        CharacterEntry("⌊", "left floor"),
        CharacterEntry("⌋", "right floor"),
        CharacterEntry("⟨", "left angle bracket"),
        CharacterEntry("⟩", "right angle bracket"),
        CharacterEntry("⟪", "left double angle bracket"),
        CharacterEntry("⟫", "right double angle bracket"),
        CharacterEntry("⟦", "left double square bracket"),
        CharacterEntry("⟧", "right double square bracket"),
        CharacterEntry("⦃", "left white curly bracket"),
        CharacterEntry("⦄", "right white curly bracket"),
        CharacterEntry("⦅", "left white parenthesis"),
        CharacterEntry("⦆", "right white parenthesis"),
        CharacterEntry("⟬", "left white tortoise shell bracket"),
        CharacterEntry("⟭", "right white tortoise shell bracket"),
        CharacterEntry("⟮", "left flattened parenthesis"),
        CharacterEntry("⟯", "right flattened parenthesis"),
        CharacterEntry("‖", "double vertical line norm"),
    ]

    private static let mathGeometry: [CharacterEntry] = [
        CharacterEntry("°", "degree"),
        CharacterEntry("⟂", "perpendicular"),
        CharacterEntry("∥", "parallel"),
        CharacterEntry("∦", "not parallel"),
        CharacterEntry("∠", "angle"),
        CharacterEntry("∡", "measured angle"),
        CharacterEntry("∢", "spherical angle"),
        CharacterEntry("⊿", "right triangle"),
        CharacterEntry("⌀", "diameter"),
    ]

    private static let mathFractions: [CharacterEntry] = [
        CharacterEntry("½", "one half"),
        CharacterEntry("⅓", "one third"),
        CharacterEntry("⅔", "two thirds"),
        CharacterEntry("¼", "one quarter"),
        CharacterEntry("¾", "three quarters"),
        CharacterEntry("⅕", "one fifth"),
        CharacterEntry("⅖", "two fifths"),
        CharacterEntry("⅗", "three fifths"),
        CharacterEntry("⅘", "four fifths"),
        CharacterEntry("⅙", "one sixth"),
        CharacterEntry("⅚", "five sixths"),
        CharacterEntry("⅐", "one seventh"),
        CharacterEntry("⅛", "one eighth"),
        CharacterEntry("⅜", "three eighths"),
        CharacterEntry("⅝", "five eighths"),
        CharacterEntry("⅞", "seven eighths"),
        CharacterEntry("⅑", "one ninth"),
        CharacterEntry("⅒", "one tenth"),
        CharacterEntry("↉", "zero thirds"),
        CharacterEntry("⅟", "fraction numerator one"),
        CharacterEntry("⁄", "fraction slash"),
    ]

    /// Primes, plus combining accents: type the letter, then pick the
    /// accent (x then ⃗ gives x⃗). The grid draws combining marks on a
    /// dotted circle (`CharacterEntry.display`); only the mark is inserted.
    private static let mathMarks: [CharacterEntry] = [
        CharacterEntry("′", "prime"),
        CharacterEntry("″", "double prime"),
        CharacterEntry("‴", "triple prime"),
        CharacterEntry("⁗", "quadruple prime"),
        CharacterEntry("‵", "reversed prime"),
        CharacterEntry("\u{20D7}", "vector arrow accent (combining)"),
        CharacterEntry("\u{0302}", "hat circumflex accent (combining)"),
        CharacterEntry("\u{0304}", "bar macron mean accent (combining)"),
        CharacterEntry("\u{0305}", "overline accent (combining)"),
        CharacterEntry("\u{0307}", "dot derivative accent (combining)"),
        CharacterEntry("\u{0308}", "double dot second derivative accent (combining)"),
        CharacterEntry("\u{0303}", "tilde accent (combining)"),
        CharacterEntry("\u{030C}", "check caron accent (combining)"),
        CharacterEntry("\u{0301}", "acute accent (combining)"),
        CharacterEntry("\u{0300}", "grave accent (combining)"),
    ]

    private static let calculus: [CharacterEntry] = [
        CharacterEntry("∂", "partial derivative"),
        CharacterEntry("∆", "delta increment / Laplacian"),
        CharacterEntry("∇", "nabla / del"),
        CharacterEntry("ⅆ", "double-struck d differential"),
        CharacterEntry("ⅅ", "double-struck capital D"),
        CharacterEntry("ⅇ", "double-struck e Euler number"),
        CharacterEntry("ⅈ", "double-struck i imaginary unit"),
        CharacterEntry("ⅉ", "double-struck j imaginary unit"),
        CharacterEntry("∑", "sum"),
        CharacterEntry("⅀", "double-struck sum"),
        CharacterEntry("∏", "product"),
        CharacterEntry("∐", "coproduct"),
        CharacterEntry("∫", "integral"),
        CharacterEntry("∬", "double integral"),
        CharacterEntry("∭", "triple integral"),
        CharacterEntry("⨌", "quadruple integral"),
        CharacterEntry("∮", "contour integral"),
        CharacterEntry("∯", "surface integral"),
        CharacterEntry("∰", "volume integral"),
        CharacterEntry("∱", "clockwise integral"),
        CharacterEntry("∲", "clockwise contour integral"),
        CharacterEntry("∳", "anticlockwise contour integral"),
        CharacterEntry("⨍", "integral with bar principal value"),
    ]

    private static let setTheory: [CharacterEntry] = [
        CharacterEntry("∅", "empty set"),
        CharacterEntry("∈", "element of"),
        CharacterEntry("∉", "not element of"),
        CharacterEntry("∊", "small element of"),
        CharacterEntry("∋", "contains as member"),
        CharacterEntry("∌", "does not contain"),
        CharacterEntry("∍", "small contains as member"),
        CharacterEntry("∩", "intersection"),
        CharacterEntry("∪", "union"),
        CharacterEntry("⋂", "big intersection"),
        CharacterEntry("⋃", "big union"),
        CharacterEntry("⊎", "multiset union"),
        CharacterEntry("∖", "set minus difference"),
        CharacterEntry("∁", "complement"),
        CharacterEntry("△", "symmetric difference"),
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
        CharacterEntry("⊓", "square cap meet"),
        CharacterEntry("⊔", "square cup join disjoint union"),
        CharacterEntry("⨅", "big meet infimum"),
        CharacterEntry("⨆", "big join disjoint union supremum"),
        CharacterEntry("⊏", "square subset"),
        CharacterEntry("⊐", "square superset"),
        CharacterEntry("⊑", "square subset or equal"),
        CharacterEntry("⊒", "square superset or equal"),
    ]

    private static let logic: [CharacterEntry] = [
        CharacterEntry("¬", "not"),
        CharacterEntry("∧", "and"),
        CharacterEntry("∨", "or"),
        CharacterEntry("⋀", "big and"),
        CharacterEntry("⋁", "big or"),
        CharacterEntry("⊻", "xor"),
        CharacterEntry("⊼", "nand"),
        CharacterEntry("⊽", "nor"),
        CharacterEntry("∀", "for all"),
        CharacterEntry("∃", "exists"),
        CharacterEntry("∄", "does not exist"),
        CharacterEntry("⊤", "true top tautology"),
        CharacterEntry("⊥", "false bottom contradiction"),
        CharacterEntry("→", "right arrow / implies"),
        CharacterEntry("⇒", "implies"),
        CharacterEntry("⟹", "long implies"),
        CharacterEntry("⇏", "does not imply"),
        CharacterEntry("⟸", "long implied by"),
        CharacterEntry("↔", "left right arrow / iff"),
        CharacterEntry("⇔", "if and only if"),
        CharacterEntry("⟺", "long if and only if"),
        CharacterEntry("↮", "not iff"),
        CharacterEntry("≡", "equivalent identical"),
        CharacterEntry("≢", "not equivalent"),
        CharacterEntry("⊢", "proves turnstile"),
        CharacterEntry("⊬", "does not prove"),
        CharacterEntry("⊣", "left tack"),
        CharacterEntry("⊨", "models entails"),
        CharacterEntry("⊭", "does not entail"),
        CharacterEntry("⊩", "forces"),
        CharacterEntry("⊸", "multimap linear implication"),
        CharacterEntry("↯", "contradiction"),
        CharacterEntry("∴", "therefore"),
        CharacterEntry("∵", "because"),
        CharacterEntry("□", "necessity box"),
        CharacterEntry("◇", "possibility diamond"),
    ]

    // MARK: - Math letters

    private static let mathLetters: [CharacterEntry] = unique([
        CharacterEntry("ℵ", "aleph cardinal"),
        CharacterEntry("ℶ", "beth cardinal"),
        CharacterEntry("ℷ", "gimel"),
        CharacterEntry("ℸ", "dalet"),
        CharacterEntry("ℏ", "h-bar reduced Planck constant"),
        CharacterEntry("ℎ", "Planck constant italic h"),
        CharacterEntry("ℓ", "script l length"),
        CharacterEntry("℘", "Weierstrass p power set"),
        CharacterEntry("ℜ", "real part"),
        CharacterEntry("ℑ", "imaginary part"),
        CharacterEntry("ℯ", "script e"),
        CharacterEntry("ℊ", "script g"),
        CharacterEntry("ℴ", "script o order"),
        CharacterEntry("ϑ", "theta symbol variant"),
        CharacterEntry("ϕ", "phi symbol variant"),
        CharacterEntry("ϵ", "lunate epsilon variant"),
        CharacterEntry("ϰ", "kappa symbol variant"),
        CharacterEntry("ϱ", "rho symbol variant"),
        CharacterEntry("ϖ", "pi symbol variant"),
        CharacterEntry("℧", "mho inverted ohm"),
    ] +
        // Script capitals that live in the Letterlike block.
        flat("ℬℰℱℋℐℒℳℛ") +
        // Fraktur (the Letterlike block fills the C H I R Z holes).
        flat("𝔄𝔅ℭ𝔇𝔈𝔉𝔊ℌℑ𝔍𝔎𝔏𝔐𝔑𝔒𝔓𝔔ℜ𝔖𝔗𝔘𝔙𝔚𝔛𝔜ℨ") +
        flat("𝔞𝔟𝔠𝔡𝔢𝔣𝔤𝔥𝔦𝔧𝔨𝔩𝔪𝔫𝔬𝔭𝔮𝔯𝔰𝔱𝔲𝔳𝔴𝔵𝔶𝔷") +
        // Double-struck (blackboard bold).
        flat("𝔸𝔹ℂ𝔻𝔼𝔽𝔾ℍ𝕀𝕁𝕂𝕃𝕄ℕ𝕆ℙℚℝ𝕊𝕋𝕌𝕍𝕎𝕏𝕐ℤ") +
        flat("𝕒𝕓𝕔𝕕𝕖𝕗𝕘𝕙𝕚𝕛𝕜𝕝𝕞𝕟𝕠𝕡𝕢𝕣𝕤𝕥𝕦𝕧𝕨𝕩𝕪𝕫") +
        flat("𝟘𝟙𝟚𝟛𝟜𝟝𝟞𝟟𝟠𝟡") +
        flat("ℾℽℿℼ")
    )

    // MARK: - Keyboard

    private static let keyboard: [CharacterEntry] = [
        CharacterEntry("⌘", "command cmd key"),
        CharacterEntry("⌥", "option alt key"),
        CharacterEntry("⌃", "control ctrl key"),
        CharacterEntry("⇧", "shift key"),
        CharacterEntry("⇪", "caps lock key"),
        CharacterEntry("🌐", "globe fn function key"),
        CharacterEntry("⎋", "escape esc key"),
        CharacterEntry("⇥", "tab key"),
        CharacterEntry("⇤", "back tab key"),
        CharacterEntry("↩", "return key"),
        CharacterEntry("⌤", "enter key"),
        CharacterEntry("⏎", "return symbol"),
        CharacterEntry("⌫", "delete backspace key"),
        CharacterEntry("⌦", "forward delete key"),
        CharacterEntry("⌧", "clear key"),
        CharacterEntry("␣", "space bar"),
        CharacterEntry("⇞", "page up key"),
        CharacterEntry("⇟", "page down key"),
        CharacterEntry("↖", "home key"),
        CharacterEntry("↘", "end key"),
        CharacterEntry("←", "left arrow key"),
        CharacterEntry("→", "right arrow key"),
        CharacterEntry("↑", "up arrow key"),
        CharacterEntry("↓", "down arrow key"),
        CharacterEntry("⏏", "eject key"),
        CharacterEntry("⏻", "power button"),
        CharacterEntry("⎙", "print screen key"),
        CharacterEntry("⌨", "keyboard"),
    ]

    // MARK: - Typography

    private static let typoPunctuation: [CharacterEntry] = [
        CharacterEntry("—", "em dash"),
        CharacterEntry("–", "en dash"),
        CharacterEntry("‒", "figure dash"),
        CharacterEntry("―", "horizontal bar quotation dash"),
        CharacterEntry("⸺", "two-em dash"),
        CharacterEntry("⸻", "three-em dash"),
        CharacterEntry("‐", "hyphen"),
        CharacterEntry("\u{2011}", "non-breaking hyphen"),
        CharacterEntry("…", "ellipsis"),
        CharacterEntry("·", "middle dot interpunct"),
        CharacterEntry("‧", "hyphenation point"),
        CharacterEntry("¦", "broken bar"),
        CharacterEntry("⁓", "swung dash"),
        CharacterEntry("¿", "inverted question mark"),
        CharacterEntry("¡", "inverted exclamation mark"),
        CharacterEntry("‽", "interrobang"),
        CharacterEntry("⸘", "inverted interrobang"),
        CharacterEntry("⸮", "reversed question mark irony"),
        CharacterEntry("⁇", "double question mark"),
        CharacterEntry("⁈", "question exclamation mark"),
        CharacterEntry("⁉", "exclamation question mark"),
        CharacterEntry("‼", "double exclamation mark"),
    ]

    private static let typoQuotes: [CharacterEntry] = [
        CharacterEntry("“", "left double quotation mark"),
        CharacterEntry("”", "right double quotation mark"),
        CharacterEntry("‘", "left single quotation mark"),
        CharacterEntry("’", "right single quotation mark apostrophe"),
        CharacterEntry("„", "low double quotation mark"),
        CharacterEntry("‚", "low single quotation mark"),
        CharacterEntry("‟", "reversed double quotation mark"),
        CharacterEntry("‛", "reversed single quotation mark"),
        CharacterEntry("«", "left guillemet"),
        CharacterEntry("»", "right guillemet"),
        CharacterEntry("‹", "left single guillemet"),
        CharacterEntry("›", "right single guillemet"),
        CharacterEntry("❝", "heavy double turned comma quotation ornament"),
        CharacterEntry("❞", "heavy double comma quotation ornament"),
        CharacterEntry("❛", "heavy single turned comma quotation ornament"),
        CharacterEntry("❜", "heavy single comma quotation ornament"),
    ]

    private static let typoReference: [CharacterEntry] = [
        CharacterEntry("†", "dagger obelisk footnote"),
        CharacterEntry("‡", "double dagger footnote"),
        CharacterEntry("§", "section sign"),
        CharacterEntry("¶", "pilcrow paragraph sign"),
        CharacterEntry("⁋", "reversed pilcrow"),
        CharacterEntry("※", "reference mark"),
        CharacterEntry("⁂", "asterism"),
        CharacterEntry("⁑", "two asterisks"),
        CharacterEntry("⁎", "low asterisk"),
        CharacterEntry("⁕", "flower punctuation mark"),
        CharacterEntry("⁖", "three dot punctuation"),
        CharacterEntry("⁘", "four dot punctuation"),
        CharacterEntry("⁙", "five dot punctuation"),
        CharacterEntry("⁜", "dotted cross"),
        CharacterEntry("⸎", "editorial coronis"),
        CharacterEntry("❧", "rotated floral heart fleuron hedera"),
        CharacterEntry("☙", "reversed rotated floral heart fleuron"),
        CharacterEntry("❦", "floral heart fleuron"),
    ]

    private static let typoLegal: [CharacterEntry] = [
        CharacterEntry("©", "copyright"),
        CharacterEntry("®", "registered trademark"),
        CharacterEntry("™", "trademark"),
        CharacterEntry("℠", "service mark"),
        CharacterEntry("℗", "sound recording copyright"),
        CharacterEntry("№", "numero number sign"),
        CharacterEntry("℅", "care of"),
        CharacterEntry("℀", "account of"),
        CharacterEntry("℁", "addressed to the subject"),
        CharacterEntry("℆", "cada una"),
        CharacterEntry("℡", "telephone sign"),
        CharacterEntry("℞", "prescription take"),
        CharacterEntry("℮", "estimated sign"),
    ]

    // MARK: - Currency

    private static let currency: [CharacterEntry] =
        flat("$€£¥¢¤₿₹₽₺₩₪₫₴₦₱₲₵₸₼₾₡₭₮") +
        flat("₨₣₤₧₠₢₥₯₰₳")

    // MARK: - Units

    private static let units: [CharacterEntry] = [
        CharacterEntry("°", "degree"),
        CharacterEntry("℃", "degree Celsius"),
        CharacterEntry("℉", "degree Fahrenheit"),
        CharacterEntry("\u{212A}", "kelvin sign"),
        CharacterEntry("\u{212B}", "angstrom sign"),
        CharacterEntry("µ", "micro sign"),
        CharacterEntry("\u{2126}", "ohm sign"),
        CharacterEntry("℧", "mho siemens"),
        CharacterEntry("‰", "per mille per thousand"),
        CharacterEntry("‱", "per ten thousand basis point"),
        CharacterEntry("′", "foot minute"),
        CharacterEntry("″", "inch second"),
        CharacterEntry("ℓ", "liter litre"),
        CharacterEntry("℔", "pound lb"),
        CharacterEntry("℥", "ounce"),
        CharacterEntry("℈", "scruple"),
    ]

    // MARK: - Numbers

    private static let romanNumerals: [CharacterEntry] =
        flat("ⅠⅡⅢⅣⅤⅥⅦⅧⅨⅩⅪⅫⅬⅭⅮⅯⅰⅱⅲⅳⅴⅵⅶⅷ") +
        flat("ⅸⅹⅺⅻⅼⅽⅾⅿↀↁↂ")

    private static let circledNumbers: [CharacterEntry] =
        flat("⓪①②③④⑤⑥⑦⑧⑨⑩⑪⑫⑬⑭⑮⑯⑰⑱⑲⑳⓿❶❷") +
        flat("❸❹❺❻❼❽❾❿⓫⓬⓭⓮⓯⓰⓱⓲⓳⓴⓵⓶⓷⓸⓹⓺") +
        flat("⓻⓼⓽⓾➀➁➂➃➄➅➆➇➈➉➊➋➌➍➎➏➐➑➒➓")

    private static let enclosedNumbers: [CharacterEntry] =
        flat("⑴⑵⑶⑷⑸⑹⑺⑻⑼⑽⑾⑿⒀⒁⒂⒃⒄⒅⒆⒇⒈⒉⒊⒋") +
        flat("⒌⒍⒎⒏⒐⒑⒒⒓⒔⒕⒖⒗⒘⒙⒚⒛🄀🄁🄂🄃🄄🄅🄆🄇") +
        flat("🄈🄉🄊")

    // MARK: - Symbols

    private static let checks: [CharacterEntry] = [
        CharacterEntry("✓", "check mark"),
        CharacterEntry("✔", "heavy check mark"),
        CharacterEntry("☐", "ballot box empty checkbox"),
        CharacterEntry("☑", "ballot box with check"),
        CharacterEntry("☒", "ballot box with x"),
        CharacterEntry("✗", "ballot x cross"),
        CharacterEntry("✘", "heavy ballot x cross"),
        CharacterEntry("✕", "multiplication x"),
        CharacterEntry("✖", "heavy multiplication x"),
        CharacterEntry("⨯", "vector cross product"),
    ]

    private static let stars: [CharacterEntry] =
        flat("★☆✦✧✩✪✫✬✭✮✯✰✱✲✳✴✵✶✷✸✹✺✻✼") +
        flat("✽✾✿❀❁❂❃❄❅❆❇❈❉❊❋")

    private static let shapes: [CharacterEntry] =
        flat("•◦‣⁃⁌⁍●○◉◎◍◌◐◑◒◓◔◕◯⬤■□▢▣") +
        flat("▤▥▦▧▨▩▪▫◼◻▲△▴▵▶▷▸▹►▻▼▽▾▿") +
        flat("◀◁◂◃◄◅◢◣◤◥◸◹◺◿◆◇◈◊⬟⬠⬡⬢⬣")

    private static let games: [CharacterEntry] = [
        CharacterEntry("♠", "spade suit"),
        CharacterEntry("♥", "heart suit"),
        CharacterEntry("♦", "diamond suit"),
        CharacterEntry("♣", "club suit"),
        CharacterEntry("♤", "white spade suit"),
        CharacterEntry("♡", "white heart suit"),
        CharacterEntry("♢", "white diamond suit"),
        CharacterEntry("♧", "white club suit"),
        CharacterEntry("♔", "white chess king"),
        CharacterEntry("♕", "white chess queen"),
        CharacterEntry("♖", "white chess rook"),
        CharacterEntry("♗", "white chess bishop"),
        CharacterEntry("♘", "white chess knight"),
        CharacterEntry("♙", "white chess pawn"),
        CharacterEntry("♚", "black chess king"),
        CharacterEntry("♛", "black chess queen"),
        CharacterEntry("♜", "black chess rook"),
        CharacterEntry("♝", "black chess bishop"),
        CharacterEntry("♞", "black chess knight"),
        CharacterEntry("♟", "black chess pawn"),
        CharacterEntry("⚀", "die face 1 dice"),
        CharacterEntry("⚁", "die face 2 dice"),
        CharacterEntry("⚂", "die face 3 dice"),
        CharacterEntry("⚃", "die face 4 dice"),
        CharacterEntry("⚄", "die face 5 dice"),
        CharacterEntry("⚅", "die face 6 dice"),
        CharacterEntry("⛀", "white draughts man checkers"),
        CharacterEntry("⛁", "white draughts king checkers"),
        CharacterEntry("⛂", "black draughts man checkers"),
        CharacterEntry("⛃", "black draughts king checkers"),
    ]

    private static let misc: [CharacterEntry] =
        flat("☎☏✆✉✂✄✎✏✐✑✒☚☛☜☝☞☟⚠☢☣☠☮☯☸") +
        flat("✝✞✟☦☪✡☥♻♲⚙⚖⚛⚕⚒⚔⚑⚐☀☁☂☃☄☼☽") +
        flat("☾♀♂⚥⚢⚣⚧☺☹☻♨")

    // MARK: - IPA (International Phonetic Alphabet)

    //
    // Only the symbols that are not plain ASCII letters. Combining
    // diacritics and tone marks go after the letter they modify.

    private static let ipaVowels: [CharacterEntry] = [
        CharacterEntry("ɨ", "close central unrounded vowel"),
        CharacterEntry("ʉ", "close central rounded vowel"),
        CharacterEntry("ɯ", "close back unrounded vowel"),
        CharacterEntry("ɪ", "near-close front unrounded vowel (lax i)"),
        CharacterEntry("ʏ", "near-close front rounded vowel"),
        CharacterEntry("ʊ", "near-close back rounded vowel (lax u)"),
        CharacterEntry("ø", "close-mid front rounded vowel"),
        CharacterEntry("ɘ", "close-mid central unrounded vowel"),
        CharacterEntry("ɵ", "close-mid central rounded vowel"),
        CharacterEntry("ɤ", "close-mid back unrounded vowel"),
        CharacterEntry("ə", "schwa mid central vowel"),
        CharacterEntry("ɛ", "open-mid front unrounded vowel"),
        CharacterEntry("œ", "open-mid front rounded vowel"),
        CharacterEntry("ɜ", "open-mid central unrounded vowel"),
        CharacterEntry("ɞ", "open-mid central rounded vowel"),
        CharacterEntry("ʌ", "open-mid back unrounded vowel"),
        CharacterEntry("ɔ", "open-mid back rounded vowel"),
        CharacterEntry("æ", "near-open front unrounded vowel"),
        CharacterEntry("ɐ", "near-open central vowel"),
        CharacterEntry("ɶ", "open front rounded vowel"),
        CharacterEntry("ɑ", "open back unrounded vowel"),
        CharacterEntry("ɒ", "open back rounded vowel"),
        CharacterEntry("ɚ", "r-colored schwa vowel"),
        CharacterEntry("ɝ", "r-colored open-mid central vowel"),
    ]

    private static let ipaPulmonic: [CharacterEntry] = [
        CharacterEntry("ʈ", "voiceless retroflex plosive"),
        CharacterEntry("ɖ", "voiced retroflex plosive"),
        CharacterEntry("ɟ", "voiced palatal plosive"),
        CharacterEntry("ɡ", "voiced velar plosive (IPA g)"),
        CharacterEntry("ɢ", "voiced uvular plosive"),
        CharacterEntry("ʔ", "glottal stop plosive"),
        CharacterEntry("ɱ", "labiodental nasal"),
        CharacterEntry("ɳ", "retroflex nasal"),
        CharacterEntry("ɲ", "palatal nasal (gn)"),
        CharacterEntry("ŋ", "velar nasal (ng)"),
        CharacterEntry("ɴ", "uvular nasal"),
        CharacterEntry("ʙ", "bilabial trill"),
        CharacterEntry("ʀ", "uvular trill"),
        CharacterEntry("ⱱ", "labiodental flap"),
        CharacterEntry("ɾ", "alveolar tap flap"),
        CharacterEntry("ɽ", "retroflex flap"),
        CharacterEntry("ɸ", "voiceless bilabial fricative"),
        CharacterEntry("β", "voiced bilabial fricative"),
        CharacterEntry("θ", "voiceless dental fricative (th in thin)"),
        CharacterEntry("ð", "voiced dental fricative (th in this)"),
        CharacterEntry("ʃ", "voiceless postalveolar fricative (sh)"),
        CharacterEntry("ʒ", "voiced postalveolar fricative (s in measure)"),
        CharacterEntry("ʂ", "voiceless retroflex fricative"),
        CharacterEntry("ʐ", "voiced retroflex fricative"),
        CharacterEntry("ç", "voiceless palatal fricative"),
        CharacterEntry("ʝ", "voiced palatal fricative"),
        CharacterEntry("ɣ", "voiced velar fricative"),
        CharacterEntry("χ", "voiceless uvular fricative"),
        CharacterEntry("ʁ", "voiced uvular fricative (French r)"),
        CharacterEntry("ħ", "voiceless pharyngeal fricative"),
        CharacterEntry("ʕ", "voiced pharyngeal fricative"),
        CharacterEntry("ɦ", "voiced glottal fricative"),
        CharacterEntry("ɬ", "voiceless alveolar lateral fricative"),
        CharacterEntry("ɮ", "voiced alveolar lateral fricative"),
        CharacterEntry("ʋ", "labiodental approximant"),
        CharacterEntry("ɹ", "alveolar approximant (English r)"),
        CharacterEntry("ɻ", "retroflex approximant"),
        CharacterEntry("ɰ", "velar approximant"),
        CharacterEntry("ɭ", "retroflex lateral approximant"),
        CharacterEntry("ʎ", "palatal lateral approximant (gli)"),
        CharacterEntry("ʟ", "velar lateral approximant"),
    ]

    private static let ipaNonPulmonic: [CharacterEntry] = [
        CharacterEntry("ʘ", "bilabial click"),
        CharacterEntry("ǀ", "dental click"),
        CharacterEntry("ǃ", "postalveolar click"),
        CharacterEntry("ǂ", "palatoalveolar click"),
        CharacterEntry("ǁ", "alveolar lateral click"),
        CharacterEntry("ɓ", "bilabial implosive"),
        CharacterEntry("ɗ", "dental alveolar implosive"),
        CharacterEntry("ʄ", "palatal implosive"),
        CharacterEntry("ɠ", "velar implosive"),
        CharacterEntry("ʛ", "uvular implosive"),
        CharacterEntry("ʼ", "ejective"),
    ]

    private static let ipaOther: [CharacterEntry] = [
        CharacterEntry("ʍ", "voiceless labial-velar fricative (wh)"),
        CharacterEntry("ɥ", "labial-palatal approximant"),
        CharacterEntry("ʜ", "voiceless epiglottal fricative"),
        CharacterEntry("ʢ", "voiced epiglottal fricative"),
        CharacterEntry("ʡ", "epiglottal plosive"),
        CharacterEntry("ɕ", "voiceless alveolo-palatal fricative"),
        CharacterEntry("ʑ", "voiced alveolo-palatal fricative"),
        CharacterEntry("ɺ", "alveolar lateral flap"),
        CharacterEntry("ɧ", "simultaneous sh and x (Swedish sj)"),
        CharacterEntry("ʧ", "voiceless postalveolar affricate (ch) ligature"),
        CharacterEntry("ʤ", "voiced postalveolar affricate (j) ligature"),
        CharacterEntry("ʦ", "voiceless alveolar affricate (ts) ligature"),
        CharacterEntry("ʣ", "voiced alveolar affricate (dz) ligature"),
    ]

    private static let ipaSuprasegmentals: [CharacterEntry] = [
        CharacterEntry("ˈ", "primary stress"),
        CharacterEntry("ˌ", "secondary stress"),
        CharacterEntry("ː", "long"),
        CharacterEntry("ˑ", "half-long"),
        CharacterEntry("\u{0306}", "extra-short (combining)"),
        CharacterEntry("|", "minor foot group"),
        CharacterEntry("‖", "major intonation group"),
        CharacterEntry("‿", "linking absence of a break"),
        CharacterEntry("ꜛ", "upstep"),
        CharacterEntry("ꜜ", "downstep"),
        CharacterEntry("↗", "global rise"),
        CharacterEntry("↘", "global fall"),
    ]

    private static let ipaTones: [CharacterEntry] = [
        CharacterEntry("˥", "extra-high tone letter"),
        CharacterEntry("˦", "high tone letter"),
        CharacterEntry("˧", "mid tone letter"),
        CharacterEntry("˨", "low tone letter"),
        CharacterEntry("˩", "extra-low tone letter"),
        CharacterEntry("\u{030B}", "extra-high tone (combining)"),
        CharacterEntry("\u{0301}", "high tone (combining)"),
        CharacterEntry("\u{0304}", "mid tone (combining)"),
        CharacterEntry("\u{0300}", "low tone (combining)"),
        CharacterEntry("\u{030F}", "extra-low tone (combining)"),
        CharacterEntry("\u{030C}", "rising tone (combining)"),
        CharacterEntry("\u{0302}", "falling tone (combining)"),
        CharacterEntry("\u{1DC4}", "high rising tone (combining)"),
        CharacterEntry("\u{1DC5}", "low rising tone (combining)"),
        CharacterEntry("\u{1DC8}", "rising-falling tone (combining)"),
    ]

    private static let ipaDiacritics: [CharacterEntry] = [
        CharacterEntry("\u{0325}", "voiceless ring below (combining)"),
        CharacterEntry("\u{030A}", "voiceless ring above (combining)"),
        CharacterEntry("\u{032C}", "voiced (combining)"),
        CharacterEntry("ʰ", "aspirated"),
        CharacterEntry("\u{0339}", "more rounded (combining)"),
        CharacterEntry("\u{031C}", "less rounded (combining)"),
        CharacterEntry("\u{031F}", "advanced (combining)"),
        CharacterEntry("\u{0320}", "retracted (combining)"),
        CharacterEntry("\u{0308}", "centralized (combining)"),
        CharacterEntry("\u{033D}", "mid-centralized (combining)"),
        CharacterEntry("\u{0329}", "syllabic (combining)"),
        CharacterEntry("\u{030D}", "syllabic above (combining)"),
        CharacterEntry("\u{032F}", "non-syllabic (combining)"),
        CharacterEntry("˞", "rhoticity r-colored"),
        CharacterEntry("\u{0324}", "breathy voiced (combining)"),
        CharacterEntry("\u{0330}", "creaky voiced (combining)"),
        CharacterEntry("\u{033C}", "linguolabial (combining)"),
        CharacterEntry("ʷ", "labialized"),
        CharacterEntry("ʲ", "palatalized"),
        CharacterEntry("ˠ", "velarized"),
        CharacterEntry("ˤ", "pharyngealized"),
        CharacterEntry("\u{0334}", "velarized or pharyngealized (combining)"),
        CharacterEntry("\u{031D}", "raised (combining)"),
        CharacterEntry("\u{031E}", "lowered (combining)"),
        CharacterEntry("\u{0318}", "advanced tongue root (combining)"),
        CharacterEntry("\u{0319}", "retracted tongue root (combining)"),
        CharacterEntry("\u{032A}", "dental (combining)"),
        CharacterEntry("\u{033A}", "apical (combining)"),
        CharacterEntry("\u{033B}", "laminal (combining)"),
        CharacterEntry("\u{0303}", "nasalized (combining)"),
        CharacterEntry("ⁿ", "nasal release"),
        CharacterEntry("ˡ", "lateral release"),
        CharacterEntry("\u{031A}", "no audible release (combining)"),
        CharacterEntry("\u{0361}", "tie bar above affricate (combining)"),
        CharacterEntry("\u{035C}", "tie bar below (combining)"),
    ]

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
        flat("⮐⮑⮕") +
        // Dingbat arrows: heavier, decorative, common in running text.
        flat("➔➘➙➚➛➜➝➞➟➠➢➣➤➥➦➧➨➩➪➫") +
        flat("➬➭➮➯➱➲➳➴➵➶➷➸➹➺➻➼➽➾")
    )
}
