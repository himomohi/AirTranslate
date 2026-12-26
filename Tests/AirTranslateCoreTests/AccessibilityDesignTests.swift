import AppKit
import Foundation
import Testing
@testable import AirTranslate

@Suite("Accessibility design tokens and floating caption controls")
struct AccessibilityDesignTests {
    private static func relativeLuminance(hex: UInt32) -> Double {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        func linearize(_ c: Double) -> Double {
            c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linearize(r) + 0.7152 * linearize(g) + 0.0722 * linearize(b)
    }

    private static func contrastRatio(_ fg: UInt32, _ bg: UInt32) -> Double {
        let l1 = relativeLuminance(hex: fg)
        let l2 = relativeLuminance(hex: bg)
        return (max(l1, l2) + 0.05) / (min(l1, l2) + 0.05)
    }

    @Test
    func lightModeSemanticPairsMeetWCAGAA() {
        let light = AirTranslateDesign.Palette.lightHex
        let pairs: [(String, UInt32, UInt32)] = [
            ("onAccent/accent", light.onAccent, light.accent),
            ("onAccent/accentBright", light.onAccent, light.accentBright),
            ("accent/raised", light.accent, light.raised),
            ("accent/raisedHover", light.accent, light.raisedHover),
            ("accent/canvas", light.accent, light.canvas),
            ("accent/accentSoft", light.accent, light.accentSoft),
            ("accentBright/canvas", light.accentBright, light.canvas),
            ("live/raised", light.live, light.raised),
            ("live/raisedHover", light.live, light.raisedHover),
            ("live/canvas", light.live, light.canvas),
            ("live/liveSoft", light.live, light.liveSoft),
            ("paused/raised", light.paused, light.raised),
            ("paused/raisedHover", light.paused, light.raisedHover),
            ("paused/canvas", light.paused, light.canvas),
            ("paused/pausedSoft", light.paused, light.pausedSoft),
            ("warning/raised", light.warning, light.raised),
            ("warning/canvas", light.warning, light.canvas),
            ("danger/raised", light.danger, light.raised),
            ("danger/raisedHover", light.danger, light.raisedHover),
            ("danger/canvas", light.danger, light.canvas),
            ("danger/dangerSoft", light.danger, light.dangerSoft),
        ]
        for (name, fg, bg) in pairs {
            let ratio = Self.contrastRatio(fg, bg)
            #expect(ratio >= 4.5, "Light mode pair \(name) contrast \(ratio) is below 4.5:1")
        }
    }

    @Test
    func darkModeSemanticPairsMeetWCAGAA() {
        let dark = AirTranslateDesign.Palette.darkHex
        let pairs: [(String, UInt32, UInt32)] = [
            ("onAccent/accent", dark.onAccent, dark.accent),
            ("onAccent/accentBright", dark.onAccent, dark.accentBright),
            ("accent/raised", dark.accent, dark.raised),
            ("accent/canvas", dark.accent, dark.canvas),
            ("accent/accentSoft", dark.accent, dark.accentSoft),
            ("live/raised", dark.live, dark.raised),
            ("live/liveSoft", dark.live, dark.liveSoft),
            ("paused/raised", dark.paused, dark.raised),
            ("paused/pausedSoft", dark.paused, dark.pausedSoft),
            ("danger/raised", dark.danger, dark.raised),
            ("danger/dangerSoft", dark.danger, dark.dangerSoft),
        ]
        for (name, fg, bg) in pairs {
            let ratio = Self.contrastRatio(fg, bg)
            #expect(ratio >= 4.5, "Dark mode pair \(name) contrast \(ratio) is below 4.5:1")
        }
    }

    @Test
    @MainActor
    func floatingCaptionPanelAcceptsKeyboardFocusAndPersistsAlwaysShowControls() {
        let panel = FloatingCaptionPanel(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 120),
            styleMask: [.borderless, .nonactivatingPanel, .resizable],
            backing: .buffered,
            defer: false
        )
        #expect(panel.canBecomeKey)

        let suiteName = "AirTranslate.AccessibilityDesignTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let session = TranslationSessionStore(settingsDefaults: defaults, screenshotDemoEnabled: false)
        #expect(!session.alwaysShowFloatingCaptionControls)
        session.alwaysShowFloatingCaptionControls = true
        session.floatingCaptionStyle.backdrop = .none
        session.cycleFloatingCaptionBackdrop()
        #expect(session.floatingCaptionStyle.backdrop != .none)

        let restored = TranslationSessionStore(settingsDefaults: defaults, screenshotDemoEnabled: false)
        #expect(restored.alwaysShowFloatingCaptionControls)
    }

    @Test
    func verifiedModelManifestCacheRoundTrips() throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("AirTranslate-CacheTest-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }

        let fp = VerifiedModelFileFingerprint(
            sha256: String(repeating: "a", count: 64),
            size: 123,
            modificationTime: 1_700_000_000,
            inode: 42,
            device: 7
        )
        VerifiedModelFileFingerprint.saveCache(["model.bin": fp], in: tmp)
        let loaded = VerifiedModelFileFingerprint.loadCache(in: tmp)
        #expect(loaded["model.bin"] == fp)
    }
}
