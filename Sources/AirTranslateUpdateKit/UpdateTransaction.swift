import Darwin
import Foundation

package struct UpdateTransaction: Codable, Sendable {
    package enum LaunchResult { case opened, failed, uncertain }
    package enum Outcome { case installed, restored, unchanged, retainedBackup }

    let id: UUID
    package let original: UpdateBundle
    let replacement: UpdateBundle
    private let confirmedIdentityChange: Bool

    // 설치 대상은 실행 중인 앱으로 고정하고, 그 옆의 전용 폴더만 교체에 사용한다.
    func stagingDirectory(for app: URL) -> URL {
        app.deletingLastPathComponent().appending(path: ".AirTranslate-update-\(id.uuidString)", directoryHint: .isDirectory)
    }

    func stagedApp(for app: URL) -> URL {
        stagingDirectory(for: app).appending(path: "AirTranslate.app", directoryHint: .isDirectory)
    }

    package static func prepare(
        at app: URL, from source: URL, release: String, quarantine: [String: Any],
        confirmIdentityChange: Bool = false
    ) throws -> Self {
        let files = FileManager.default
        guard !app.path.hasPrefix("/Volumes/"), !app.pathComponents.contains("AppTranslocation"),
              !quarantine.isEmpty, files.isWritableFile(atPath: app.path),
              files.isWritableFile(atPath: app.deletingLastPathComponent().path) else {
            throw UpdateError.unavailable
        }
        let current = try UpdateBundle.read(app)
        let candidate = try UpdateBundle.read(source)
        guard current.accepts(candidate, release: release) else { throw UpdateError.invalidVersion }
        let transaction = Self(
            id: UUID(), original: current, replacement: candidate, confirmedIdentityChange: confirmIdentityChange
        )
        let directory = transaction.stagingDirectory(for: app)
        try files.createDirectory(at: directory, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        do {
            try Task.checkCancellation()
            var staged = transaction.stagedApp(for: app)
            try files.copyItem(at: source, to: staged)
            var properties = URLResourceValues()
            properties.quarantineProperties = quarantine
            try staged.setResourceValues(properties)
            try transaction.validate(at: app)
            return transaction
        } catch {
            try? files.removeItem(at: directory)
            throw error
        }
    }

    package func validate(at app: URL) throws {
        let staged = stagedApp(for: app)
        guard original.accepts(replacement, release: replacement.version),
              try UpdateBundle.read(app) == original, try UpdateBundle.read(staged) == replacement,
              try staged.resourceValues(forKeys: [.quarantinePropertiesKey]).quarantineProperties != nil else {
            throw UpdateError.invalidBundle
        }
        do {
            try UpdateBundle.checkSigningContinuity(from: app, to: staged)
        } catch UpdateError.signingIdentityChanged where confirmedIdentityChange {
            // 사용자가 이번 교체에 한해 동의했다. 두 앱의 서명 무결성과 해시는 위에서 별도로 검증한다.
        }
    }

    // 교체 이전에 취소하거나 준비가 끝나지 않은 경우에만 호출한다.
    package func cancel(at app: URL) {
        guard (try? UpdateBundle.read(stagedApp(for: app))) == replacement else { return }
        try? FileManager.default.removeItem(at: stagingDirectory(for: app))
    }

    private func swap(_ app: URL) throws {
        guard renamex_np(app.path, stagedApp(for: app).path, UInt32(RENAME_SWAP)) == 0 else {
            throw UpdateError.replacementFailed
        }
    }

    @MainActor
    package func install(
        at app: URL, isRunning: () -> Bool, open: (UpdateBundle) async -> LaunchResult
    ) async -> Outcome {
        do {
            try validate(at: app)
            guard !isRunning() else {
                cancel(at: app)
                return .unchanged
            }
            try swap(app)
        } catch {
            cancel(at: app)
            if !isRunning(), (try? UpdateBundle.read(app)) == original { _ = await open(original) }
            return .unchanged
        }

        let backup = stagedApp(for: app)
        guard (try? UpdateBundle.read(backup)) == original else { return .retainedBackup }
        let result: LaunchResult
        if (try? UpdateBundle.read(app)) == replacement {
            result = await open(replacement)
        } else {
            result = .failed
        }
        switch result {
        case .opened:
            if (try? UpdateBundle.read(backup)) == original {
                try? FileManager.default.removeItem(at: stagingDirectory(for: app))
            }
            return .installed
        case .uncertain:
            // 새 앱이 아직 실행 중일 수 있으면 그 밑에서 파일을 교체하지 않는다.
            return .retainedBackup
        case .failed:
            guard !isRunning(), (try? UpdateBundle.read(backup)) == original else { return .retainedBackup }
            if !FileManager.default.fileExists(atPath: app.path) {
                // 사용자가 macOS 경고에서 새 앱을 휴지통으로 옮긴 경우 빈 위치에만 복구한다.
                guard renamex_np(backup.path, app.path, UInt32(RENAME_EXCL)) == 0 else { return .retainedBackup }
                _ = rmdir(stagingDirectory(for: app).path)
            } else {
                guard (try? UpdateBundle.read(app)) == replacement else { return .retainedBackup }
                do { try swap(app) } catch { return .retainedBackup }
            }
            guard (try? UpdateBundle.read(app)) == original else { return .retainedBackup }
            cancel(at: app)
            return await open(original) == .opened ? .restored : .unchanged
        }
    }
}
