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
        return "\u{25CC}" + character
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
