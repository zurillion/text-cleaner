import AppKit
import Carbon.HIToolbox
import Combine
import Foundation
import ServiceManagement

extension Notification.Name {
    static let dockIconPreferenceChanged = Notification.Name("TextCleaner.dockIconChanged")
    static let pickerHotKeyChanged = Notification.Name("TextCleaner.pickerHotKeyChanged")
    static let emojiPickerHotKeyChanged = Notification.Name("TextCleaner.emojiPickerHotKeyChanged")
    static let selectionHotKeyChanged = Notification.Name("TextCleaner.selectionHotKeyChanged")
}

/// User-overridable configuration for one of the built-in actions:
/// which kind it is, and whether it appears in the popup. The list
/// order in `AppSettings.actionPreferences` is the popup display
/// order, so numeric shortcuts (1, 2, …) follow it automatically.
struct ActionPreference: Codable, Equatable, Hashable, Identifiable {
    let kind: TextActionKind
    var enabled: Bool
    var id: TextActionKind { kind }
}

/// Observable store for user preferences other than the global hotkey
/// (which lives in `HotKeySettings` because it predates this store).
final class AppSettings: ObservableObject {
    static let shared = AppSettings()

    private enum Key {
        static let showDockIcon              = "TextCleaner.showDockIcon"
        static let popupTheme                = "TextCleaner.popupTheme"
        static let centerShortcut            = "TextCleaner.centerShortcut"
        static let actionPreferences         = "TextCleaner.actionPreferences"
        static let pickerShortcut            = "TextCleaner.pickerShortcut"
        static let emojiPickerShortcut       = "TextCleaner.emojiPickerShortcut"
        static let selectionShortcut         = "TextCleaner.selectionShortcut"
        static let recentPickedCharacters    = "TextCleaner.recentPickedCharacters"
        static let recentPickedEmojis        = "TextCleaner.recentPickedEmojis"
        static let separatorAfterKinds       = "TextCleaner.separatorAfterKinds"
        static let didMigrateHTMLSeparator   = "TextCleaner.didMigrateHTMLSeparator"
    }

    /// How many entries the picker's Recent section keeps. Pushing a
    /// new pick beyond this drops the oldest entry.
    static let recentCharactersLimit = 15

    @Published var showDockIcon: Bool {
        didSet {
            UserDefaults.standard.set(showDockIcon, forKey: Key.showDockIcon)
            NotificationCenter.default.post(name: .dockIconPreferenceChanged, object: nil)
        }
    }

    @Published var theme: PopupTheme {
        didSet {
            UserDefaults.standard.set(theme.rawValue, forKey: Key.popupTheme)
        }
    }

    @Published var centerShortcut: KeyboardShortcut {
        didSet {
            if let data = try? JSONEncoder().encode(centerShortcut) {
                UserDefaults.standard.set(data, forKey: Key.centerShortcut)
            }
        }
    }

    /// Global hotkey that opens the Unicode picker window.
    @Published var pickerShortcut: KeyboardShortcut {
        didSet {
            if let data = try? JSONEncoder().encode(pickerShortcut) {
                UserDefaults.standard.set(data, forKey: Key.pickerShortcut)
            }
            NotificationCenter.default.post(name: .pickerHotKeyChanged, object: nil)
        }
    }

    /// Global hotkey that opens the Emoji picker window.
    @Published var emojiPickerShortcut: KeyboardShortcut {
        didSet {
            if let data = try? JSONEncoder().encode(emojiPickerShortcut) {
                UserDefaults.standard.set(data, forKey: Key.emojiPickerShortcut)
            }
            NotificationCenter.default.post(name: .emojiPickerHotKeyChanged, object: nil)
        }
    }

    /// Global hotkey that opens the popup on the frontmost app's
    /// selection instead of the clipboard.
    @Published var selectionShortcut: KeyboardShortcut {
        didSet {
            if let data = try? JSONEncoder().encode(selectionShortcut) {
                UserDefaults.standard.set(data, forKey: Key.selectionShortcut)
            }
            NotificationCenter.default.post(name: .selectionHotKeyChanged, object: nil)
        }
    }

    /// Characters the user most recently picked from the Unicode
    /// picker, newest first, capped at `recentCharactersLimit`.
    /// Persisted as a plain `[String]` in UserDefaults.
    @Published var recentPickedCharacters: [String] {
        didSet {
            UserDefaults.standard.set(recentPickedCharacters, forKey: Key.recentPickedCharacters)
        }
    }

    /// Emojis the user most recently picked, newest first, capped at
    /// `recentCharactersLimit`. Kept separate from the Unicode list so
    /// the two pickers don't pollute each other's Recent section.
    @Published var recentPickedEmojis: [String] {
        didSet {
            UserDefaults.standard.set(recentPickedEmojis, forKey: Key.recentPickedEmojis)
        }
    }

    /// LRU-style record: pull the pick to the front and drop the
    /// oldest if we're past the limit.
    func recordPickedCharacter(_ character: String) {
        recentPickedCharacters = Self.promoting(character, in: recentPickedCharacters)
    }

    func recordPickedEmoji(_ emoji: String) {
        recentPickedEmojis = Self.promoting(emoji, in: recentPickedEmojis)
    }

    private static func promoting(_ pick: String, in list: [String]) -> [String] {
        var next = list
        next.removeAll { $0 == pick }
        next.insert(pick, at: 0)
        if next.count > recentCharactersLimit {
            next = Array(next.prefix(recentCharactersLimit))
        }
        return next
    }

    @Published var actionPreferences: [ActionPreference] {
        didSet {
            if let data = try? JSONEncoder().encode(actionPreferences) {
                UserDefaults.standard.set(data, forKey: Key.actionPreferences)
            }
        }
    }

    /// Kinds that have a visual separator drawn immediately after them,
    /// both in the Settings list and (between enabled actions) in the
    /// popup. Anchoring a separator to the action above it means it
    /// survives reordering and enable/disable without bookkeeping.
    @Published var separatorAfterKinds: Set<TextActionKind> {
        didSet {
            UserDefaults.standard.set(
                separatorAfterKinds.map(\.rawValue),
                forKey: Key.separatorAfterKinds
            )
        }
    }

    func toggleSeparator(afterKind kind: TextActionKind) {
        if separatorAfterKinds.contains(kind) {
            separatorAfterKinds.remove(kind)
        } else {
            separatorAfterKinds.insert(kind)
        }
    }

    /// Mirrors `SMAppService.mainApp.status`. We don't persist this to
    /// UserDefaults because the system already tracks the registration
    /// — the source of truth is SMAppService itself, queried at init.
    /// Always `false` on macOS < 13 (SMAppService didn't exist before
    /// Ventura); the toggle is hidden in that case, see
    /// `Self.supportsLaunchAtLogin`.
    @Published var launchAtLogin: Bool {
        didSet {
            guard launchAtLogin != oldValue, !suppressLaunchAtLoginSync else { return }
            applyLaunchAtLogin(newValue: launchAtLogin, previous: oldValue)
        }
    }

    /// Whether the host OS supports SMAppService-based launch at login.
    /// The Settings view uses this to hide the toggle on Monterey, where
    /// the API simply isn't available.
    static var supportsLaunchAtLogin: Bool {
        if #available(macOS 13, *) { return true } else { return false }
    }

    private var suppressLaunchAtLoginSync = false

    static var defaultCenterShortcut: KeyboardShortcut {
        KeyboardShortcut(
            keyCode: UInt32(kVK_ANSI_C),
            modifierFlags: [.option]
        )
    }

    static var defaultPickerShortcut: KeyboardShortcut {
        KeyboardShortcut(
            keyCode: UInt32(kVK_ANSI_U),
            modifierFlags: [.control, .option, .command]
        )
    }

    static var defaultEmojiPickerShortcut: KeyboardShortcut {
        KeyboardShortcut(
            keyCode: UInt32(kVK_ANSI_E),
            modifierFlags: [.control, .option, .command]
        )
    }

    static var defaultSelectionShortcut: KeyboardShortcut {
        KeyboardShortcut(
            keyCode: UInt32(kVK_ANSI_C),
            modifierFlags: [.control, .option, .command]
        )
    }

    static var defaultActionPreferences: [ActionPreference] {
        TextActionKind.allCases.map { ActionPreference(kind: $0, enabled: $0.defaultEnabled) }
    }

    /// Separators drawn on a fresh install: one between the original
    /// text-processing actions (now including the HTML-conversion pair)
    /// and the Unicode styles, one between the upside-down / reverse pair
    /// and the rest of the styles.
    static var defaultSeparatorAfterKinds: Set<TextActionKind> {
        [.htmlToPlainText, .reverse]
    }

    private init() {
        let defaults = UserDefaults.standard
        defaults.register(defaults: [
            Key.showDockIcon: true,
            Key.popupTheme:   PopupTheme.system.rawValue,
        ])
        self.showDockIcon = defaults.bool(forKey: Key.showDockIcon)
        let raw = defaults.string(forKey: Key.popupTheme) ?? PopupTheme.system.rawValue
        self.theme = PopupTheme(rawValue: raw) ?? .system

        if let data = defaults.data(forKey: Key.centerShortcut),
           let decoded = try? JSONDecoder().decode(KeyboardShortcut.self, from: data) {
            self.centerShortcut = decoded
        } else {
            self.centerShortcut = Self.defaultCenterShortcut
        }

        if let data = defaults.data(forKey: Key.pickerShortcut),
           let decoded = try? JSONDecoder().decode(KeyboardShortcut.self, from: data) {
            self.pickerShortcut = decoded
        } else {
            self.pickerShortcut = Self.defaultPickerShortcut
        }

        if let data = defaults.data(forKey: Key.emojiPickerShortcut),
           let decoded = try? JSONDecoder().decode(KeyboardShortcut.self, from: data) {
            self.emojiPickerShortcut = decoded
        } else {
            self.emojiPickerShortcut = Self.defaultEmojiPickerShortcut
        }

        if let data = defaults.data(forKey: Key.selectionShortcut),
           let decoded = try? JSONDecoder().decode(KeyboardShortcut.self, from: data) {
            self.selectionShortcut = decoded
        } else {
            self.selectionShortcut = Self.defaultSelectionShortcut
        }

        self.recentPickedCharacters =
            defaults.stringArray(forKey: Key.recentPickedCharacters) ?? []
        self.recentPickedEmojis =
            defaults.stringArray(forKey: Key.recentPickedEmojis) ?? []

        if let data = defaults.data(forKey: Key.actionPreferences) {
            self.actionPreferences = Self.decodePreferences(from: data)
        } else {
            self.actionPreferences = Self.defaultActionPreferences
        }

        // Missing key = first run, seed with the defaults. An explicitly
        // saved empty array (the user removed every separator) stays
        // empty.
        var separators: Set<TextActionKind>
        if let raw = defaults.stringArray(forKey: Key.separatorAfterKinds) {
            separators = Set(raw.compactMap(TextActionKind.init(rawValue:)))
        } else {
            separators = Self.defaultSeparatorAfterKinds
        }
        // One-time migration: the HTML-conversion actions were inserted
        // into section 1 (right after Clean URL), so the section-1/2
        // boundary separator moves from `.cleanURL` down past them to
        // `.htmlToPlainText`. Only touch a set that still carries the old
        // boundary, and only once — a user who later customises separators
        // is never second-guessed.
        if !defaults.bool(forKey: Key.didMigrateHTMLSeparator) {
            if separators.contains(.cleanURL) {
                separators.remove(.cleanURL)
                separators.insert(.htmlToPlainText)
                defaults.set(separators.map(\.rawValue), forKey: Key.separatorAfterKinds)
            }
            defaults.set(true, forKey: Key.didMigrateHTMLSeparator)
        }
        self.separatorAfterKinds = separators

        if #available(macOS 13, *) {
            self.launchAtLogin = SMAppService.mainApp.status == .enabled
        } else {
            self.launchAtLogin = false
        }
    }

    /// Refreshes `launchAtLogin` from the system. Call this when the
    /// Settings window comes to the front so the toggle reflects any
    /// changes the user made in System Settings → Login Items while
    /// the app was running. No-op on macOS < 13.
    func refreshLaunchAtLogin() {
        guard #available(macOS 13, *) else { return }
        let actual = SMAppService.mainApp.status == .enabled
        if actual != launchAtLogin {
            suppressLaunchAtLoginSync = true
            launchAtLogin = actual
            suppressLaunchAtLoginSync = false
        }
    }

    private func applyLaunchAtLogin(newValue: Bool, previous: Bool) {
        guard #available(macOS 13, *) else { return }
        let service = SMAppService.mainApp
        do {
            if newValue {
                if service.status != .enabled {
                    try service.register()
                }
            } else {
                if service.status != .notRegistered {
                    try service.unregister()
                }
            }
        } catch {
            NSLog("TextMagician: failed to update launch-at-login: \(error)")
            // Roll back the published value without re-entering didSet.
            suppressLaunchAtLoginSync = true
            launchAtLogin = previous
            suppressLaunchAtLoginSync = false
        }
    }

    /// Decodes the saved list leniently: unknown kinds are dropped and
    /// any kinds present in `TextActionKind.allCases` but missing from
    /// the saved list are inserted at their canonical position — right
    /// after the nearest preceding kind from `allCases` that's already in
    /// the list — rather than appended at the end. This way a newly
    /// shipped built-in action turns up where it was designed to live
    /// (e.g. the HTML actions right after Clean URL) instead of at the
    /// bottom of an existing user's list, while their custom order is
    /// otherwise preserved. Newly added kinds arrive at their
    /// `defaultEnabled` state.
    private static func decodePreferences(from data: Data) -> [ActionPreference] {
        struct Raw: Codable { let kind: String; var enabled: Bool }
        let raws = (try? JSONDecoder().decode([Raw].self, from: data)) ?? []
        var result: [ActionPreference] = raws.compactMap { raw in
            guard let kind = TextActionKind(rawValue: raw.kind) else { return nil }
            return ActionPreference(kind: kind, enabled: raw.enabled)
        }
        let all = TextActionKind.allCases
        for (idx, kind) in all.enumerated() {
            if result.contains(where: { $0.kind == kind }) { continue }
            // Find the insertion point: just after the nearest preceding
            // allCases kind that's already in the list. Walking backwards
            // (and checking the live `result`) keeps several consecutive
            // new kinds in their canonical order.
            var insertAt = result.count
            var j = idx - 1
            while j >= 0 {
                if let pos = result.firstIndex(where: { $0.kind == all[j] }) {
                    insertAt = pos + 1
                    break
                }
                j -= 1
            }
            result.insert(
                ActionPreference(kind: kind, enabled: kind.defaultEnabled),
                at: insertAt
            )
        }
        return result
    }
}
