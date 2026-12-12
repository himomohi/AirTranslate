import AirTranslateUpdateKit
import AppKit
import Darwin
import OSLog

@main
enum AirTranslateUpdater {
    private static let logger = Logger(subsystem: "dev.appcaster.AirTranslate", category: "Update")
    @MainActor
    static func main() {
        // 별도 대상 경로나 실행 명령을 받지 않는다. 도구를 담은 앱만 교체할 수 있다.
        let parentPID = getppid()
        guard CommandLine.arguments.count == 2, let executable = Bundle.main.executableURL,
              let parent = NSRunningApplication(processIdentifier: parentPID),
              let app = parent.bundleURL?.resolvingSymlinksInPath(),
              executable.resolvingSymlinksInPath().path == app.appending(path: "Contents/Helpers/AirTranslateUpdater").path,
              parent.executableURL?.resolvingSymlinksInPath().path == app.appending(path: "Contents/MacOS/AirTranslate").path,
              let update = try? JSONDecoder().decode(UpdateTransaction.self, from: Data(CommandLine.arguments[1].utf8)),
              parent.bundleIdentifier == update.original.identifier else { return }

        do {
            try update.validate(at: app)
            try UpdateHandoff.send(UpdateHandoff.ready, to: .standardOutput)
            // 부모가 정상 종료 직전에 보낸 신호가 있어야 한다. 취소·비정상 종료·시간 초과는 무시한다.
            try UpdateHandoff.expect(UpdateHandoff.commit, from: .standardInput, timeout: 120_000)
        } catch {
            update.cancel(at: app)
            return
        }

        // 복구 대화상자를 닫은 뒤에도 비동기 실행 결과를 받을 때까지 이벤트 루프를 유지한다.
        let application = NSApplication.shared
        application.setActivationPolicy(.accessory)
        Task { @MainActor in
            await complete(update, at: app, parentPID: parentPID)
            application.terminate(nil)
        }
        application.run()
    }

    @MainActor
    private static func complete(_ update: UpdateTransaction, at app: URL, parentPID: pid_t) async {
        let deadline = ContinuousClock.now + .seconds(30)
        while kill(parentPID, 0) == 0 || isRunning(update.original.identifier) {
            guard ContinuousClock.now < deadline else {
                update.cancel(at: app)
                return
            }
            try? await Task.sleep(for: .milliseconds(100))
        }
        let outcome = await update.install(at: app, isRunning: { isRunning(update.original.identifier) }) { expected in
            let first = await launch(app, expected: expected)
            guard first == .failed, expected != update.original,
                  (try? UpdateBundle.read(app)) == expected else { return first }
            // macOS 자체 승인은 사용자에게 맡긴다. 기존 앱은 결정이 끝날 때까지 보존한다.
            let retry = askToRetry()
            if retry || isRunning(expected.identifier) {
                guard (try? UpdateBundle.read(app)) == expected else { return .uncertain }
                return await launch(app, expected: expected)
            }
            return .failed
        }
        logger.notice("업데이트 처리 결과 \(String(describing: outcome), privacy: .public)")
        if outcome != .installed && outcome != .restored { showFailure() }
    }

    @MainActor
    private static func runningApp(_ identifier: String) -> NSRunningApplication? {
        NSRunningApplication.runningApplications(withBundleIdentifier: identifier).first {
            !$0.isTerminated && $0.processIdentifier > 0 && kill($0.processIdentifier, 0) == 0
        }
    }

    @MainActor
    private static func isRunning(_ identifier: String) -> Bool {
        runningApp(identifier) != nil
    }

    @MainActor
    private static func launch(_ app: URL, expected: UpdateBundle) async -> UpdateTransaction.LaunchResult {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = false
        configuration.allowsRunningApplicationSubstitution = false
        configuration.promptsUserIfNeeded = true
        let running: NSRunningApplication
        do {
            running = try await NSWorkspace.shared.openApplication(at: app, configuration: configuration)
        } catch {
            // 실행 거부 직후에는 거부된 임시 프로세스가 잠시 실행 목록에 남는다.
            logger.notice("macOS 실행 요청 실패 \((error as NSError).code, privacy: .public)")
            for _ in 0..<20 {
                try? await Task.sleep(for: .milliseconds(100))
                guard let pending = runningApp(expected.identifier) else { return .failed }
                if pending.isFinishedLaunching { break }
            }
            guard let pending = runningApp(expected.identifier) else { return .failed }
            running = pending
        }
        let deadline = ContinuousClock.now + .seconds(30)
        repeat {
            try? await Task.sleep(for: .milliseconds(100))
            guard !running.isTerminated, running.processIdentifier > 0,
                  kill(running.processIdentifier, 0) == 0 else { return .failed }
        } while !running.isFinishedLaunching && ContinuousClock.now < deadline
        guard running.isFinishedLaunching, running.bundleIdentifier == expected.identifier,
              let opened = running.bundleURL?.resolvingSymlinksInPath(),
              opened.path == app.path || opened.pathComponents.contains("AppTranslocation"),
              (try? UpdateBundle.read(opened)) == expected,
              (try? UpdateBundle.read(app)) == expected else {
            return isRunning(expected.identifier) ? .uncertain : .failed
        }
        return .opened
    }

    @MainActor
    private static func askToRetry() -> Bool {
        let message: String
        let restore: String
        let retry: String
        switch Locale.preferredLanguages.first?.prefix(2) {
        case "ko":
            message = "새 버전을 열지 못했습니다. macOS가 실행을 차단했다면 시스템 설정의 개인정보 보호 및 보안에서 AirTranslate를 확인한 후 다시 시도하세요."
            restore = "이전 버전 복구"
            retry = "다시 시도"
        case "ja":
            message = "新版を開けませんでした。macOS が起動をブロックした場合は、システム設定の「プライバシーとセキュリティ」で AirTranslate を確認してから再試行してください。"
            restore = "前のバージョンに戻す"
            retry = "再試行"
        case "zh":
            message = "无法打开新版本。如果 macOS 阻止启动，请在系统设置的「隐私与安全性」中检查 AirTranslate，然后重试。"
            restore = "恢复上一版本"
            retry = "重试"
        default:
            message = "The new version couldn’t open. If macOS blocked it, review AirTranslate in System Settings → Privacy & Security before retrying."
            restore = "Restore Previous Version"
            retry = "Retry"
        }
        let alert = NSAlert()
        alert.messageText = "AirTranslate"
        alert.informativeText = message
        alert.addButton(withTitle: restore)
        alert.addButton(withTitle: retry)
        NSApplication.shared.activate()
        return alert.runModal() == .alertSecondButtonReturn
    }

    @MainActor
    private static func showFailure() {
        let alert = NSAlert()
        alert.messageText = "AirTranslate"
        switch Locale.preferredLanguages.first?.prefix(2) {
        case "ko": alert.informativeText = "업데이트를 완료하지 못했습니다. 앱 버전을 확인하고 필요하면 설치 파일을 직접 열어 주세요."
        case "ja": alert.informativeText = "アップデートを完了できませんでした。バージョンを確認し、必要ならインストーラーを開いてください。"
        case "zh": alert.informativeText = "未能完成更新。请检查应用版本，必要时手动打开安装文件。"
        default: alert.informativeText = "The update could not be confirmed. Check the app version and open the installer manually if needed."
        }
        alert.runModal()
    }
}
