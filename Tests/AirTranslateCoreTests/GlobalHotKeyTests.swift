import Carbon.HIToolbox
import Foundation
import Testing
@testable import AirTranslate

struct GlobalHotKeyTests {
    @Test func defaultIsOptionCommandO() {
        let shortcut = KeyboardShortcutSetting.readScreenDefault
        #expect(shortcut.modifiers == UInt32(cmdKey | optionKey))
        #expect(shortcut.displayString.hasPrefix("⌥⌘"))
        #expect(shortcut.isValid)
    }

    @Test func displayStringOrdersModifiersAndNamesSpecialKeys() {
        let all = UInt32(cmdKey | optionKey | controlKey | shiftKey)
        #expect(KeyboardShortcutSetting(keyCode: UInt32(kVK_Space), modifiers: all).displayString == "⌃⌥⇧⌘Space")
        #expect(KeyboardShortcutSetting(keyCode: UInt32(kVK_F5), modifiers: UInt32(controlKey)).displayString == "⌃F5")
        #expect(KeyboardShortcutSetting(keyCode: UInt32(kVK_LeftArrow), modifiers: UInt32(cmdKey)).displayString == "⌘←")
    }

    @Test func codableRoundTrip() throws {
        let shortcut = KeyboardShortcutSetting(keyCode: 12, modifiers: UInt32(controlKey | shiftKey))
        let decoded = try JSONDecoder().decode(KeyboardShortcutSetting.self, from: JSONEncoder().encode(shortcut))
        #expect(decoded == shortcut)
    }

    @Test func modifierValidationRequiresCommandOptionOrControl() {
        #expect(!KeyboardShortcutSetting.isValid(modifiers: 0))
        #expect(!KeyboardShortcutSetting.isValid(modifiers: UInt32(shiftKey)))
        #expect(KeyboardShortcutSetting.isValid(modifiers: UInt32(cmdKey)))
        #expect(KeyboardShortcutSetting.isValid(modifiers: UInt32(optionKey | shiftKey)))
        #expect(KeyboardShortcutSetting.isValid(modifiers: UInt32(controlKey)))
    }

    @Test func carbonModifiersFromEventFlags() {
        #expect(KeyboardShortcutSetting.carbonModifiers(from: [.command, .option]) == UInt32(cmdKey | optionKey))
        #expect(KeyboardShortcutSetting.carbonModifiers(from: [.shift, .capsLock]) == UInt32(shiftKey))
    }

    @Test func outOfRangeKeyCodeUsesFallbackLabel() {
        #expect(KeyboardShortcutSetting.keyName(for: 70_000) == "Key 70000")
    }

    @Test func decodingRejectsOutOfRangeKeyCode() {
        let data = Data(#"{"keyCode":70000,"modifiers":256}"#.utf8)
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(KeyboardShortcutSetting.self, from: data)
        }
    }

    @Test @MainActor func loadingOutOfRangeRecordDisablesShortcut() throws {
        let defaults = try #require(UserDefaults(suiteName: "GlobalHotKeyTests.\(UUID())"))
        defaults.set(Data(#"{"keyCode":70000,"modifiers":256}"#.utf8), forKey: "AirTranslate.readScreenShortcut")
        #expect(ReadScreenShortcut(defaults: defaults).setting == nil)
    }

    @Test @MainActor func replacementRegistersBeforeReleasingAndKeepsOldOnFailure() {
        let registrar = FakeHotKeyRegistrar()
        let hotKey = GlobalHotKey(registrar: registrar) {}
        let first = KeyboardShortcutSetting.readScreenDefault
        let second = KeyboardShortcutSetting(keyCode: UInt32(kVK_ANSI_P), modifiers: UInt32(cmdKey))

        #expect(hotKey.register(first))
        #expect(registrar.events == ["register 2"])

        // Unchanged combo: no-op.
        #expect(hotKey.register(first))
        #expect(registrar.events.count == 1)

        // Refused replacement keeps the current registration.
        registrar.refuse = true
        #expect(!hotKey.register(second))
        #expect(hotKey.registeredShortcut == first)
        #expect(registrar.active.count == 1)

        // Accepted replacement registers under the other ID, then releases the old one.
        registrar.refuse = false
        #expect(hotKey.register(second))
        #expect(registrar.events.suffix(2) == ["register 1", "unregister 2"])
        #expect(hotKey.registeredShortcut == second)
        #expect(registrar.active.count == 1)

        // Clearing still works.
        #expect(hotKey.register(nil))
        #expect(hotKey.registeredShortcut == nil)
        #expect(registrar.active.isEmpty)
    }

    @Test @MainActor func shortcutUpdateReportsSuccessAndPersists() throws {
        let defaults = try #require(UserDefaults(suiteName: "GlobalHotKeyTests.\(UUID())"))
        let registrar = FakeHotKeyRegistrar()
        let shortcut = ReadScreenShortcut(defaults: defaults)
        shortcut.start(registrar: registrar) {}
        let other = KeyboardShortcutSetting(keyCode: UInt32(kVK_ANSI_P), modifiers: UInt32(cmdKey))

        #expect(!shortcut.update(KeyboardShortcutSetting(keyCode: 1, modifiers: UInt32(shiftKey))))

        registrar.refuse = true
        #expect(!shortcut.update(other))
        #expect(shortcut.registrationFailed)
        #expect(shortcut.setting == .readScreenDefault)

        registrar.refuse = false
        #expect(shortcut.update(other))
        #expect(!shortcut.registrationFailed)
        #expect(ReadScreenShortcut(defaults: defaults).setting == other)

        #expect(shortcut.update(nil))
        #expect(ReadScreenShortcut(defaults: defaults).setting == nil)
        #expect(shortcut.reset())
        #expect(shortcut.setting == .readScreenDefault)
    }
}

@MainActor
private final class FakeHotKeyRegistrar: HotKeyRegistering {
    var refuse = false
    private(set) var events: [String] = []
    private(set) var active: [Int: UInt32] = [:]
    private var nextRef = 1

    func register(_ shortcut: KeyboardShortcutSetting, id: UInt32) -> EventHotKeyRef? {
        guard !refuse else { return nil }
        events.append("register \(id)")
        defer { nextRef += 1 }
        active[nextRef] = id
        return EventHotKeyRef(bitPattern: nextRef)
    }

    func unregister(_ ref: EventHotKeyRef) {
        let key = Int(bitPattern: UnsafeRawPointer(ref))
        events.append("unregister \(active[key] ?? 0)")
        active[key] = nil
    }
}
