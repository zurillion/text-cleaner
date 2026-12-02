import AppKit
import Carbon.HIToolbox

/// Reads/writes the clipboard as `NSAttributedString`, preserving any RTF
/// formatting. `paste(attributed:)` decides at write time whether the
/// outgoing text carries non-trivial styling — if it does, both RTF and
/// plain are placed on the pasteboard so the receiver can pick. Otherwise
/// only plain text is written.
enum PasteSimulator {
    /// Delay after posting ⌘V before restoring the original clipboard.
    private static let restoreDelay: TimeInterval = 0.4

    // MARK: - Read

    static func readSourceAttributed() -> NSAttributedString {
        let pb = NSPasteboard.general
        if let data = pb.data(forType: .rtfd),
           let attr = try? NSAttributedString(
                data: data,
                options: [.documentType: NSAttributedString.DocumentType.rtfd],
                documentAttributes: nil) {
            return attr
        }
        if let data = pb.data(forType: .rtf),
           let attr = try? NSAttributedString(
                data: data,
                options: [.documentType: NSAttributedString.DocumentType.rtf],
                documentAttributes: nil) {
            return attr
        }
        if let data = pb.data(forType: .html),
           let attr = try? NSAttributedString(
                data: data,
                options: [.documentType: NSAttributedString.DocumentType.html],
                documentAttributes: nil) {
            return attr
        }
        if let plain = pb.string(forType: .string), !plain.isEmpty {
            return NSAttributedString(string: plain)
        }
        return NSAttributedString()
    }

    /// Decodes the clipboard's HTML representation specifically, ignoring
    /// any competing RTF / RTFD / plain flavors. Returns nil when the
    /// clipboard carries no HTML. The HTML-conversion actions use this so
    /// they target the HTML on purpose, even when a richer flavor is also
    /// present (e.g. a Word copy that carries RTF + HTML + plain) — which
    /// is what distinguishes them from the generic "Unvaried" /
    /// "Remove formatting" actions that operate on the preferred flavor.
    static func readHTMLAttributed() -> NSAttributedString? {
        let pb = NSPasteboard.general
        guard let data = pb.data(forType: .html),
              let attr = try? NSAttributedString(
                data: data,
                options: [.documentType: NSAttributedString.DocumentType.html],
                documentAttributes: nil) else {
            return nil
        }
        return attr
    }

    // MARK: - Selection

    /// What a synthetic ⌘C copied out of the frontmost app.
    struct CapturedSelection {
        let attributed: NSAttributedString
        let html: NSAttributedString?
    }

    /// How long to wait for the user to let go of the hotkey's ⌃ / ⌥
    /// before posting ⌘C anyway, and how long to wait for the target app
    /// to update the pasteboard afterwards.
    private static let modifierReleaseTimeout: TimeInterval = 0.6
    private static let copyTimeout: TimeInterval = 0.6
    private static let pollInterval: TimeInterval = 0.015

    /// Copies the frontmost app's selection with a synthetic ⌘C, reads it
    /// back in every flavor the popup uses, then puts the user's clipboard
    /// back as it was. Calls `completion` on the main queue with nil when
    /// nothing was copied (no selection, or an app that ignores ⌘C).
    static func captureSelection(completion: @escaping (CapturedSelection?) -> Void) {
        waitForModifierRelease(deadline: Date().addingTimeInterval(modifierReleaseTimeout)) {
            let pasteboard = NSPasteboard.general
            let snapshot = snapshotItems(of: pasteboard)
            let initialCount = pasteboard.changeCount
            sendCommand(key: CGKeyCode(kVK_ANSI_C))
            waitForChange(of: pasteboard, from: initialCount,
                          deadline: Date().addingTimeInterval(copyTimeout)) { changed in
                guard changed else {
                    completion(nil)
                    return
                }
                let captured = CapturedSelection(
                    attributed: readSourceAttributed(),
                    html: readHTMLAttributed()
                )
                restore(items: snapshot, to: pasteboard)
                completion(captured.attributed.length > 0 ? captured : nil)
            }
        }
    }

    /// The hotkey is still physically held when it fires. A ⌘C posted
    /// while ⌃⌥ are down can reach the app as ⌃⌥⌘C (our own hotkey), so
    /// give the user a moment to release them.
    private static func waitForModifierRelease(deadline: Date, then body: @escaping () -> Void) {
        let held = CGEventSource.flagsState(.hidSystemState)
            .intersection([.maskControl, .maskAlternate, .maskShift])
        if held.isEmpty || Date() >= deadline {
            body()
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + pollInterval) {
            waitForModifierRelease(deadline: deadline, then: body)
        }
    }

    private static func waitForChange(
        of pb: NSPasteboard, from count: Int, deadline: Date,
        completion: @escaping (Bool) -> Void
    ) {
        if pb.changeCount != count {
            // Some apps write the flavors in several steps; let them finish.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.03) { completion(true) }
            return
        }
        if Date() >= deadline {
            completion(false)
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + pollInterval) {
            waitForChange(of: pb, from: count, deadline: deadline, completion: completion)
        }
    }

    // MARK: - Paste

    static func paste(attributed: NSAttributedString) {
        guard attributed.length > 0 else {
            NSSound.beep()
            return
        }
        let pasteboard = NSPasteboard.general
        let snapshot = snapshotItems(of: pasteboard)

        pasteboard.clearContents()
        writeAttributed(attributed, to: pasteboard)

        sendCommandV()

        DispatchQueue.main.asyncAfter(deadline: .now() + restoreDelay) {
            restore(items: snapshot, to: pasteboard)
        }
    }

    private static func writeAttributed(_ attributed: NSAttributedString, to pb: NSPasteboard) {
        let plain = attributed.string

        if hasFormatting(attributed) {
            let range = NSRange(location: 0, length: attributed.length)
            if let rtfData = try? attributed.data(
                from: range,
                documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf]
            ) {
                pb.setData(rtfData, forType: .rtf)
            }
            pb.setString(plain, forType: .string)
        } else {
            pb.setString(plain, forType: .string)
        }
    }

    /// Heuristic: any explicit bold/italic font trait, underline,
    /// strikethrough, link or non-default color counts as formatting.
    private static func hasFormatting(_ attr: NSAttributedString) -> Bool {
        guard attr.length > 0 else { return false }
        let fullRange = NSRange(location: 0, length: attr.length)
        var formatted = false
        let fm = NSFontManager.shared
        let defaultFont = NSFont.systemFont(ofSize: 13)

        attr.enumerateAttributes(in: fullRange, options: []) { attrs, _, stop in
            if let font = attrs[.font] as? NSFont {
                // NSFont.boldSystemFont gets its bold-ness from the
                // system descriptor's weight rather than the symbolic
                // .bold trait, so ⌘B in the editor produces a font
                // whose symbolicTraits don't contain .bold even though
                // NSFontManager reports it as bold. Ask NSFontManager
                // too (it's the API we used to set the trait), and
                // flag any family/size change so explicit Fonts-panel
                // choices survive the paste.
                let symbolic = font.fontDescriptor.symbolicTraits
                let manager = fm.traits(of: font)
                if symbolic.contains(.bold) || symbolic.contains(.italic)
                    || manager.contains(.boldFontMask) || manager.contains(.italicFontMask)
                    || abs(font.pointSize - defaultFont.pointSize) > 0.01
                    || font.familyName != defaultFont.familyName {
                    formatted = true; stop.pointee = true; return
                }
            }
            if let style = attrs[.underlineStyle] as? Int, style != 0 {
                formatted = true; stop.pointee = true; return
            }
            if let style = attrs[.strikethroughStyle] as? Int, style != 0 {
                formatted = true; stop.pointee = true; return
            }
            if attrs[.link] != nil {
                formatted = true; stop.pointee = true; return
            }
            if let color = attrs[.foregroundColor] as? NSColor,
               !colorIsDefault(color) {
                formatted = true; stop.pointee = true; return
            }
            if attrs[.backgroundColor] != nil {
                formatted = true; stop.pointee = true; return
            }
        }
        return formatted
    }

    private static func colorIsDefault(_ color: NSColor) -> Bool {
        // Compare against the named system text colors. These all resolve via
        // the catalog and don't have stable RGB components, so check identity
        // / catalog name first.
        if color == NSColor.labelColor { return true }
        if color == NSColor.textColor  { return true }
        guard let rgb = color.usingColorSpace(.deviceRGB) else { return false }
        // Black with full alpha is the rich-text editor default in TextEdit.
        if abs(rgb.redComponent)   < 0.01,
           abs(rgb.greenComponent) < 0.01,
           abs(rgb.blueComponent)  < 0.01,
           abs(rgb.alphaComponent - 1) < 0.01 {
            return true
        }
        return false
    }

    // MARK: - Snapshot / restore

    private static func snapshotItems(of pb: NSPasteboard) -> [[NSPasteboard.PasteboardType: Data]] {
        guard let items = pb.pasteboardItems else { return [] }
        return items.map { item in
            var dict: [NSPasteboard.PasteboardType: Data] = [:]
            for type in item.types {
                if let data = item.data(forType: type) {
                    dict[type] = data
                }
            }
            return dict
        }
    }

    private static func restore(items: [[NSPasteboard.PasteboardType: Data]], to pb: NSPasteboard) {
        guard !items.isEmpty else { return }
        pb.clearContents()
        let rebuilt: [NSPasteboardItem] = items.map { dict in
            let item = NSPasteboardItem()
            for (type, data) in dict {
                item.setData(data, forType: type)
            }
            return item
        }
        pb.writeObjects(rebuilt)
    }

    // MARK: - Cmd-V

    private static func sendCommandV() {
        sendCommand(key: CGKeyCode(kVK_ANSI_V))
    }

    /// Posts ⌘<key> with only the Command flag set, whatever modifiers
    /// are physically held.
    private static func sendCommand(key: CGKeyCode) {
        let source = CGEventSource(stateID: .combinedSessionState)

        let down = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: true)
        down?.flags = .maskCommand
        let up = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: false)
        up?.flags = .maskCommand

        let tap = CGEventTapLocation.cghidEventTap
        down?.post(tap: tap)
        up?.post(tap: tap)
    }
}
