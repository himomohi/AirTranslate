import AirTranslateUpdateKit
import AppKit
import Observation

@MainActor @Observable
final class AppUpdateModel {
    enum Failure { case install, open, signingIdentityChanged }

    enum Status {
        case checking, current, checkFailed
        case available(AppUpdateRelease, downloadFailed: Bool)
        case downloading(AppUpdateRelease, AppUpdateRelease.DiskImage, restart: Bool)
        case installing(AppUpdateRelease)
        case ready(AppUpdateRelease, URL, failure: Failure?)

        var release: AppUpdateRelease? {
            switch self {
            case .available(let release, _), .downloading(let release, _, _), .ready(let release, _, _), .installing(let release): release
            default: nil
            }
        }

        var work: Work? {
            switch self {
            case .checking: .check
            case .downloading(let release, let image, let restart): .download(release, image, restart: restart)
            default: nil
            }
        }
    }

    enum Work: Equatable {
        case check
        case download(AppUpdateRelease, AppUpdateRelease.DiskImage, restart: Bool)
    }

    static let installed = RunningAppVersion.current()
    var status: Status = .checking
    private var handoff: AppUpdateInstaller.Handoff?
    @ObservationIgnored private var installerFile: URL?
    private(set) var isReadyToTerminate = false
    var isFinishingUpdate: Bool { handoff != nil }
    @ObservationIgnored private var installation: Task<Void, Never>?

    func startDownload(restart: Bool, session: TranslationSessionStore) {
        guard case .available(let release, _) = status, let image = release.diskImage,
              !restart || session.canDownloadAndRestart else { return }
        status = .downloading(release, image, restart: restart)
    }

    func keepCurrentVersion() {
        guard case .ready(let release, let file, .signingIdentityChanged) = status else { return }
        AppUpdateService.discardDownload(file)
        installerFile = nil
        status = .available(release, downloadFailed: false)
    }

    func install(session: TranslationSessionStore, fromDownload: Bool = false, confirmIdentityChange: Bool = false) {
        guard case .ready(let release, let file, let failure) = status,
              (failure == .signingIdentityChanged) == confirmIdentityChange,
              !fromDownload || (!confirmIdentityChange && session.canDownloadAndRestart),
              session.canRestartForUpdate, installation == nil, handoff == nil else { return }
        status = .installing(release)
        installation = Task {
            defer { installation = nil }
            do {
                let helper = try await AppUpdateInstaller.prepare(
                    release: release, file: file, confirmIdentityChange: confirmIdentityChange
                )
                // 준비 중 번역이 시작되거나 사용자가 취소했다면 현재 앱을 그대로 둔다.
                guard !Task.isCancelled, session.canRestartForUpdate,
                      !fromDownload || session.canDownloadAndRestart, helper.process.isRunning else {
                    helper.finish(install: false)
                    status = .ready(release, file, failure: nil)
                    return
                }
                handoff = helper
                // 메인 액터 안에서 terminateLater의 중첩 이벤트 루프에 진입하면
                // 종료 정리 작업이 같은 액터를 기다리게 된다. 먼저 정리를 끝낸다.
                await session.finishApplicationTermination()
                isReadyToTerminate = true
                NSApp.terminate(nil)
            } catch UpdateError.signingIdentityChanged {
                status = .ready(release, file, failure: .signingIdentityChanged)
            } catch {
                status = .ready(release, file, failure: Task.isCancelled ? nil : .install)
            }
        }
    }

    func cancelInstallation() {
        installation?.cancel()
    }

    func finishTermination() {
        installation?.cancel()
        if handoff != nil, let installerFile {
            AppUpdateService.discardDownload(installerFile)
        }
        handoff?.finish(install: true)
        handoff = nil
    }

    func perform(_ work: Work, session: TranslationSessionStore) async {
        guard status.work == work else { return }
        switch work {
        case .check:
            do {
                let release = try await AppUpdateService.check(installedVersion: Self.installed.version)
                guard !Task.isCancelled, status.work == work else { return }
                status = release.map { .available($0, downloadFailed: false) } ?? .current
            } catch {
                guard !Task.isCancelled, status.work == work else { return }
                status = .checkFailed
            }
        case .download(let release, let image, let restart):
            do {
                let file = try await AppUpdateService.download(image)
                guard !Task.isCancelled, status.work == work else {
                    AppUpdateService.discardDownload(file)
                    return
                }
                installerFile = file
                status = .ready(release, file, failure: nil)
                if restart { install(session: session, fromDownload: true) }
            } catch {
                guard !Task.isCancelled, status.work == work else { return }
                status = .available(release, downloadFailed: true)
            }
        }
    }
}
