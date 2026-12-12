import AirTranslateUpdateKit
import Foundation

enum AppUpdateInstaller {
    struct Handoff: Sendable {
        let process: Process
        let signal: FileHandle

        func finish(install: Bool) {
            if install, process.isRunning {
                try? UpdateHandoff.send(UpdateHandoff.commit, to: signal)
            }
            try? signal.close()
        }
    }

    @concurrent
    static func prepare(release: AppUpdateRelease, file: URL, confirmIdentityChange: Bool = false) async throws -> Handoff {
        let app = Bundle.main.bundleURL.resolvingSymlinksInPath()
        guard let image = release.diskImage, file.lastPathComponent == image.url.lastPathComponent,
              let quarantine = try file.resourceValues(forKeys: [.quarantinePropertiesKey]).quarantineProperties else {
            throw UpdateError.invalidBundle
        }
        try image.verify(file: file)
        try Task.checkCancellation()
        let update = try stage(
            app: app, file: file, release: release.version, quarantine: quarantine,
            confirmIdentityChange: confirmIdentityChange
        )
        do {
            try Task.checkCancellation()
            guard update.original.identifier == Bundle.main.bundleIdentifier,
                  update.original.version == Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String else {
                throw UpdateError.invalidBundle
            }
            let handoff = try startHelper(app: app, update: update)
            return handoff
        } catch {
            update.cancel(at: app)
            throw error
        }
    }

    static func stage(
        app: URL, file: URL, release: String, quarantine: [String: Any], confirmIdentityChange: Bool = false
    ) throws -> UpdateTransaction {
        let mount = file.deletingLastPathComponent().appending(path: "mount-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: mount, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        // 분리하지 못한 볼륨을 재귀 삭제하지 않는다.
        defer { _ = rmdir(mount.path) }
        try diskImageTool(["attach", "-readonly", "-nobrowse", "-noautoopen", "-mountpoint", mount.path, file.path])
        defer { try? diskImageTool(["detach", mount.path]) }
        try Task.checkCancellation()
        return try UpdateTransaction.prepare(
            at: app, from: mount.appending(path: "AirTranslate.app"), release: release, quarantine: quarantine,
            confirmIdentityChange: confirmIdentityChange
        )
    }

    private static func diskImageTool(_ arguments: [String]) throws {
        let tool = Process()
        tool.executableURL = URL(fileURLWithPath: "/usr/bin/hdiutil")
        tool.arguments = arguments + ["-quiet"]
        tool.standardInput = FileHandle.nullDevice
        tool.standardOutput = FileHandle.nullDevice
        tool.standardError = FileHandle.nullDevice
        try tool.run()
        tool.waitUntilExit()
        guard tool.terminationStatus == 0 else { throw UpdateError.unavailable }
    }

    private static func startHelper(app: URL, update: UpdateTransaction) throws -> Handoff {
        let process = Process()
        let signal = Pipe()
        let response = Pipe()
        process.executableURL = app.appending(path: "Contents/Helpers/AirTranslateUpdater")
        process.arguments = [String(decoding: try JSONEncoder().encode(update), as: UTF8.self)]
        process.standardInput = signal
        process.standardOutput = response
        process.standardError = FileHandle.nullDevice
        try process.run()
        do {
            try UpdateHandoff.expect(UpdateHandoff.ready, from: response.fileHandleForReading, timeout: 15_000)
            return Handoff(process: process, signal: signal.fileHandleForWriting)
        } catch {
            try? signal.fileHandleForWriting.close()
            throw error
        }
    }
}
