import CoreServices
import Foundation
import Testing
@testable import AirTranslate
@testable import AirTranslateUpdateKit

@Suite @MainActor
struct AppUpdateTransactionTests {
    @Test func activeOrFinishingWorkBlocksRestart() throws {
        let name = "AppUpdateTransactionTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let session = TranslationSessionStore(modelAvailabilityProvider: { _, _ in [:] }, settingsDefaults: defaults)
        #expect(session.canRestartForUpdate)
        for state in [\TranslationSessionStore.isStarting, \.isRunning, \.isPaused, \.isFinishingCohere,
                      \.isFinishingNariSTT, \.isFinishingAzureMAI, \.isFinishingQwenTranslation,
                      \.isFinishingGrokSTT, \.isFoundationTranscriptCleanupRunning] {
            session[keyPath: state] = true
            #expect(!session.canRestartForUpdate)
            session[keyPath: state] = false
        }
        #expect(session.canRestartForUpdate)
    }

    @Test func wrongSignalClosedChannelAndTimeoutDoNotCommit() throws {
        let channel = Pipe()
        let input = channel.fileHandleForReading
        #expect(throws: UpdateError.invalidHandoff) {
            try UpdateHandoff.expect(UpdateHandoff.commit, from: input, timeout: 1)
        }
        try UpdateHandoff.send(UpdateHandoff.ready, to: channel.fileHandleForWriting)
        #expect(throws: UpdateError.invalidHandoff) {
            try UpdateHandoff.expect(UpdateHandoff.commit, from: input, timeout: 100)
        }
        try channel.fileHandleForWriting.close()
        #expect(throws: UpdateError.invalidHandoff) {
            try UpdateHandoff.expect(UpdateHandoff.commit, from: input, timeout: 100)
        }
    }

    @Test func versionBuildAndIdentityMustAllMatch() {
        func bundle(_ version: String, _ build: Int, _ id: String = "original") -> UpdateBundle {
            UpdateBundle(identifier: id, version: version, build: build, codeHash: Data([1]))
        }
        let current = bundle("1.9.0", 1090)
        #expect(current.accepts(bundle("1.10.0", 1100), release: "1.10.0"))
        #expect(!current.accepts(bundle("1.10.0", 1090), release: "1.10.0"))
        #expect(!current.accepts(bundle("1.10.0", 1100), release: "1.10.1"))
        #expect(!current.accepts(bundle("1.8.9", 1100), release: "1.8.9"))
        #expect(!current.accepts(bundle("1.10.0", 1100, "other"), release: "1.10.0"))
        #expect(!current.accepts(bundle("1.10.0-beta", 1100), release: "1.10.0-beta"))
    }

    @Test(arguments: [Scenario.success, .refused, .removed, .reopened, .uncertain, .tampered, .cancel])
    func exchangesOnlyVerifiedAppsAndRetainsOriginalUntilLaunch(_ scenario: Scenario) async throws {
        let files = FileManager.default
        let root = files.temporaryDirectory.resolvingSymlinksInPath().appending(path: UUID().uuidString)
        defer { try? files.removeItem(at: root) }
        let app = try makeApp(root.appending(path: "설치 위치"), build: 1)
        let source = try makeApp(root.appending(path: "source"), build: 2)
        let update = try UpdateTransaction.prepare(
            at: app, from: source, release: "1.0.2", quarantine: [kLSQuarantineTypeKey as String: kLSQuarantineTypeWebDownload]
        )
        let staged = update.stagedApp(for: app)
        if scenario == .cancel {
            update.cancel(at: app)
            #expect(!files.fileExists(atPath: staged.path))
            #expect(try UpdateBundle.read(app).build == 1)
            return
        }
        if scenario == .tampered {
            try Data("changed".utf8).write(to: staged.appending(path: "Contents/Info.plist"))
        }
        var attempts = [Int]()
        let result = await update.install(at: app, isRunning: { scenario == .reopened }) { expected in
            attempts.append(expected.build)
            #expect((try? UpdateBundle.read(app)) == expected)
            if expected.build == 2 { #expect((try? UpdateBundle.read(staged)) == update.original) }
            if scenario == .uncertain { return .uncertain }
            if scenario == .removed && expected.build == 2 {
                try? files.moveItem(at: app, to: root.appending(path: "removed.app"))
                return .failed
            }
            return scenario == .refused && expected.build == 2 ? .failed : .opened
        }
        switch scenario {
        case .success:
            #expect(result == .installed && attempts == [2])
        case .refused, .removed:
            #expect(result == .restored && attempts == [2, 1])
        case .reopened:
            #expect(result == .unchanged && attempts.isEmpty)
        case .uncertain:
            #expect(result == .retainedBackup)
            #expect(try UpdateBundle.read(staged).build == 1)
        case .tampered:
            #expect(result == .unchanged && attempts == [1])
        case .cancel:
            Issue.record("취소 후 설치 단계에 진입함")
        }
        let expectedBuild = scenario == .success || scenario == .uncertain ? 2 : 1
        #expect(try UpdateBundle.read(app).build == expectedBuild)
        if scenario != .uncertain, scenario != .tampered {
            #expect(!files.fileExists(atPath: staged.path))
        }
    }

    enum Scenario: Sendable { case success, refused, removed, reopened, uncertain, tampered, cancel }

    // 임시 복사본에만 서명하고 실제 앱을 열지 않는다.
    private func makeApp(_ directory: URL, build: Int) throws -> URL {
        let files = FileManager.default
        let app = directory.appending(path: "AirTranslate.app")
        let info: [String: Any] = [
            "CFBundleIdentifier": "test.AirTranslate.Update", "CFBundleExecutable": "AirTranslate",
            "CFBundlePackageType": "APPL", "CFBundleShortVersionString": "1.0.\(build)",
            "CFBundleVersion": "\(build)", "LSMinimumSystemVersion": "26.0", "LSMultipleInstancesProhibited": true
        ]
        for name in ["MacOS/AirTranslate", "Helpers/AirTranslateUpdater"] {
            let destination = app.appending(path: "Contents/\(name)")
            try files.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
            try files.copyItem(at: URL(fileURLWithPath: "/usr/bin/true"), to: destination)
            try files.setAttributes([.posixPermissions: 0o755], ofItemAtPath: destination.path)
        }
        try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
            .write(to: app.appending(path: "Contents/Info.plist"))
        let sign = Process()
        sign.executableURL = URL(fileURLWithPath: "/usr/bin/codesign")
        sign.arguments = ["--force", "--deep", "--sign", "-", app.path]
        sign.standardError = FileHandle.nullDevice
        try sign.run()
        sign.waitUntilExit()
        try #require(sign.terminationStatus == 0)
        return app
    }
}
