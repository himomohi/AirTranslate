import AppKit
import SwiftUI
import Testing
@testable import AirTranslate

@MainActor
struct TranscriptLibraryLayoutTests {
    @Test func resizeKeepsBothEditorsAndTheirSelection() async throws {
        let name = "TranscriptLibraryLayout.\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: name))
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer {
            defaults.removePersistentDomain(forName: name)
            try? FileManager.default.removeItem(at: directory)
        }
        let original = "These captions stay visible on your Mac while you review an earlier sentence."
        let translation = "이전 문장을 다시 읽는 동안에도 Mac에 자막이 계속 표시됩니다."
        try original.write(to: directory.appendingPathComponent("example_original.txt"), atomically: true, encoding: .utf8)
        try translation.write(to: directory.appendingPathComponent("example_translation.txt"), atomically: true, encoding: .utf8)
        let session = TranslationSessionStore(
            modelAvailabilityProvider: { _, _ in [:] },
            settingsDefaults: defaults,
            transcriptsDirectoryURL: directory
        )
        session.setTranscriptLibraryPresented(true)
        session.selectSavedTranscript("example.txt")
        let host = NSHostingView(rootView: TranscriptLibraryView(session: session))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1040, height: 660),
                              styleMask: [.titled, .resizable], backing: .buffered, defer: false)
        window.contentView = host
        defer { window.contentView = nil }

        func editors(in view: NSView) -> [NSTextView] {
            if let editor = view as? NSTextView, !editor.isFieldEditor { return [editor] }
            return view.subviews.flatMap { editors(in: $0) }
        }

        func resize(_ size: NSSize) async {
            window.setContentSize(size)
            host.layoutSubtreeIfNeeded()
            await Task.yield()
            host.layoutSubtreeIfNeeded()
        }

        func frame(of view: NSTextView) throws -> NSRect {
            let scroll = try #require(view.enclosingScrollView)
            return scroll.convert(scroll.bounds, to: host)
        }

        await resize(NSSize(width: 1040, height: 660))
        let source = try #require(editors(in: host).first { $0.string == original })
        let target = try #require(editors(in: host).first { $0.string == translation })
        let selection = (original as NSString).range(of: "Mac")
        source.setSelectedRange(selection)
        let wideSource = try frame(of: source)
        let wideTarget = try frame(of: target)
        #expect(wideSource.maxX <= wideTarget.minX)
        #expect(wideSource.height > 0 && wideTarget.height > 0)

        let minimum = NSSize(width: AirTranslateDesign.libraryMinimumWidth, height: AirTranslateDesign.libraryMinimumHeight)
        await resize(minimum)
        #expect(host.bounds.size == minimum)
        let narrowSource = try frame(of: source)
        let narrowTarget = try frame(of: target)
        #expect(host.bounds.contains(narrowSource) && host.bounds.contains(narrowTarget))
        #expect(narrowSource.height >= 30 && narrowTarget.height >= 30)
        #expect(narrowSource.maxY <= narrowTarget.minY || narrowTarget.maxY <= narrowSource.minY)
        #expect(source.selectedRange() == selection)
        #expect(target.string == translation)
    }
}
