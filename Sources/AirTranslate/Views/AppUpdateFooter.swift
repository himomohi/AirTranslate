import AppKit
import SwiftUI

struct AppUpdateFooterBadge: Equatable, Sendable {
    enum Style: Equatable, Sendable {
        case accent
        case ready
    }

    let title: String
    let systemImage: String
    let style: Style

    static func make(for status: AppUpdateModel.Status) -> Self? {
        switch status {
        case .available(let release, _):
            Self(title: AppUpdateCopy.available(release.version), systemImage: "arrow.down.circle.fill", style: .accent)
        case .downloading(let release, _, _):
            Self(title: AppUpdateCopy.downloadingShort(release.version), systemImage: "arrow.down.circle", style: .accent)
        case .ready(let release, _, _):
            Self(title: AppUpdateCopy.readyToRestart(release.version), systemImage: "arrow.clockwise.circle.fill", style: .ready)
        case .installing(let release):
            Self(title: AppUpdateCopy.installingShort(release.version), systemImage: "arrow.triangle.2.circlepath.circle", style: .accent)
        case .checking, .current, .checkFailed:
            nil
        }
    }
}

struct AppUpdateFooter: View {
    let session: TranslationSessionStore
    private var model: AppUpdateModel { session.appUpdate }
    private var installed: RunningAppVersion { AppUpdateModel.installed }
    private var status: AppUpdateModel.Status {
        get { model.status }
        nonmutating set { model.status = newValue }
    }
    @State private var isPresented = false

    var body: some View {
        let work = status.work
        let badge = AppUpdateFooterBadge.make(for: status)
        let versionLabel = installed.version.map { "v\($0)" } ?? AppUpdateCopy.unknownVersion
        Button {
            isPresented.toggle()
        } label: {
            HStack(spacing: AirTranslateDesign.Spacing.xs) {
                Text(versionLabel)
                    .monospacedDigit()
                    .foregroundStyle(AirTranslateDesign.Palette.textSecondary)
                if let badge {
                    footerBadgeView(badge)
                }
            }
            .font(AirTranslateDesign.Typography.meta)
            .padding(.vertical, 3)
        }
        .buttonStyle(.plain)
        .airFocusRing(cornerRadius: 6)
        .accessibilityIdentifier("appUpdate")
        .help(AppUpdateCopy.softwareUpdate)
        .accessibilityLabel(AppUpdateCopy.softwareUpdate)
        .accessibilityValue([installed.summary, badge?.title]
            .compactMap { $0 }.joined(separator: ", "))
        .popover(isPresented: $isPresented, arrowEdge: .top) {
            updatePanel
        }
        .onChange(of: model.presentRequestID) { _, _ in
            isPresented = true
        }
        .task(id: work) {
            if let work { await model.perform(work, session: session) }
        }
    }

    private func footerBadgeView(_ badge: AppUpdateFooterBadge) -> some View {
        let tint = badge.style == .ready ? AirTranslateDesign.Palette.live : AirTranslateDesign.Palette.accent
        let fill = badge.style == .ready ? AirTranslateDesign.Palette.liveSoft : AirTranslateDesign.Palette.accentSoft
        return Label(badge.title, systemImage: badge.systemImage)
            .foregroundStyle(tint)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(fill, in: Capsule())
            .overlay {
                Capsule().strokeBorder(tint.opacity(0.32), lineWidth: 1)
            }
    }

    private var updatePanel: some View {
        VStack(alignment: .leading, spacing: AirTranslateDesign.Spacing.sm) {
            Text(AppUpdateCopy.softwareUpdate).font(.headline)
            if let installedVersion = installed.summary {
                Text(AppUpdateCopy.installed(installedVersion)).foregroundStyle(.secondary)
            }

            switch status {
            case .checking:
                progress(AppUpdateCopy.checking)
            case .current:
                Text(AppUpdateCopy.current)
                checkButton
            case .checkFailed:
                Text(AppUpdateCopy.checkFailed)
                checkButton
                Link(AppUpdateCopy.releaseNotes, destination: AppUpdateService.releasesURL)
            case .available(let release, let downloadFailed):
                Text(AppUpdateCopy.available(release.version)).fontWeight(.semibold)
                if downloadFailed { Text(AppUpdateCopy.downloadFailed) }
                if release.diskImage != nil {
                    if session.canDownloadAndRestart {
                        Button(AppUpdateCopy.install) {
                            model.startDownload(restart: true, session: session)
                        }
                        .buttonStyle(.borderedProminent)
                        .accessibilityIdentifier("downloadAndRestart")
                        Button(AppUpdateCopy.download) {
                            model.startDownload(restart: false, session: session)
                        }
                        .accessibilityIdentifier("downloadOnly")
                    } else {
                        Text(session.canRestartForUpdate ? AppUpdateCopy.review : AppUpdateCopy.busy)
                        if session.canRestartForUpdate {
                            Button(AppUpdateCopy.download) {
                                model.startDownload(restart: false, session: session)
                            }
                            .buttonStyle(.borderedProminent)
                            .accessibilityIdentifier("downloadOnly")
                        } else {
                            Button(AppUpdateCopy.download) {
                                model.startDownload(restart: false, session: session)
                            }
                            .accessibilityIdentifier("downloadOnly")
                        }
                    }
                    Text(AppUpdateCopy.permissionNotice).font(.caption).foregroundStyle(.secondary)
                } else {
                    Text(AppUpdateCopy.manualDownload)
                }
                Link(AppUpdateCopy.releaseNotes, destination: release.notesURL)
            case .downloading(let release, _, let restart):
                progress(restart ? AppUpdateCopy.downloadingToRestart : AppUpdateCopy.downloading)
                Button(AppUpdateCopy.cancel) { status = .available(release, downloadFailed: false) }
            case .installing:
                progress(AppUpdateCopy.preparing)
                if !model.isFinishingUpdate {
                    Button(AppUpdateCopy.cancel) { model.cancelInstallation() }
                }
            case .ready(let release, let file, let failure):
                Text(AppUpdateCopy.verified(release.version)).fontWeight(.semibold)
                if failure == .open {
                    Text(AppUpdateCopy.openFailed)
                } else if failure == .install {
                    Text(AppUpdateCopy.installFailed)
                } else if failure == .signingIdentityChanged {
                    Text(AppUpdateCopy.signingIdentityChanged)
                }
                if !session.canRestartForUpdate {
                    Text(AppUpdateCopy.busy)
                } else if session.hasTranscriptContent && !session.isTranscriptPersistenceEnabled {
                    Text(AppUpdateCopy.unsaved)
                }
                if failure == .signingIdentityChanged {
                    Button(AppUpdateCopy.keepCurrent) { model.keepCurrentVersion() }
                        .accessibilityIdentifier("keepCurrentVersion")
                    Button(AppUpdateCopy.confirmChange) {
                        model.install(session: session, confirmIdentityChange: true)
                    }
                    .disabled(!session.canRestartForUpdate)
                    .accessibilityIdentifier("confirmSigningChange")
                } else {
                    Button(AppUpdateCopy.install) { model.install(session: session) }
                        .buttonStyle(.borderedProminent)
                        .disabled(!session.canRestartForUpdate)
                        .accessibilityIdentifier("installAndRestart")
                    Button(AppUpdateCopy.openInstaller) {
                        if !NSWorkspace.shared.open(file) {
                            status = .ready(release, file, failure: .open)
                        }
                    }
                    .help(AppUpdateCopy.installInstructions)
                }
                Link(AppUpdateCopy.releaseNotes, destination: release.notesURL)
            }
        }
        .padding(AirTranslateDesign.Spacing.md)
        .frame(width: 300, alignment: .leading)
        .lineLimit(nil)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var checkButton: some View {
        Button(AppUpdateCopy.check) { status = .checking }
    }

    private func progress(_ label: String) -> some View {
        ProgressView { Text(label) }.controlSize(.small)
    }
}

enum AppUpdateCopy {
    static let checkForUpdatesMenuItem = AppText.localized(
        english: "Check for Updates…", korean: "업데이트 확인…",
        japanese: "アップデートを確認…", chineseSimplified: "检查更新…"
    )
    static let softwareUpdate = AppText.localized(
        english: "Software Update", korean: "소프트웨어 업데이트", japanese: "ソフトウェアアップデート", chineseSimplified: "软件更新"
    )
    static let unknownVersion = AppText.localized(
        english: "Version unknown", korean: "버전 정보 없음", japanese: "バージョン不明", chineseSimplified: "版本未知"
    )
    static let check = AppText.localized(
        english: "Check for Updates", korean: "업데이트 확인", japanese: "アップデートを確認", chineseSimplified: "检查更新"
    )
    static let checking = AppText.localized(
        english: "Checking for updates…", korean: "업데이트 확인 중…", japanese: "アップデートを確認中…", chineseSimplified: "正在检查更新…"
    )
    static let current = AppText.localized(
        english: "AirTranslate is up to date.", korean: "최신 버전을 사용 중입니다.",
        japanese: "AirTranslate は最新です。", chineseSimplified: "AirTranslate 已是最新版本。"
    )
    static let checkFailed = AppText.localized(
        english: "Couldn’t check for updates. Try again or visit GitHub.", korean: "업데이트를 확인하지 못했습니다. 다시 시도하거나 GitHub에서 확인하세요.",
        japanese: "アップデートを確認できませんでした。もう一度試すか、GitHub をご覧ください。", chineseSimplified: "无法检查更新。请重试或前往 GitHub 查看。"
    )
    static let download = AppText.localized(
        english: "Download Only", korean: "다운로드만", japanese: "ダウンロードのみ", chineseSimplified: "仅下载"
    )
    static let downloadingToRestart = AppText.localized(
        english: "Verifying download before restart…", korean: "재시작 전 다운로드 및 검증 중…",
        japanese: "再起動前にダウンロードして検証中…", chineseSimplified: "正在下载并验证，随后重新启动…"
    )
    static let review = AppText.localized(
        english: "Download now and review your captions before restarting.", korean: "먼저 다운로드하고 재시작 전에 자막을 확인하세요.",
        japanese: "ダウンロード後、再起動前に字幕を確認してください。", chineseSimplified: "先下载，重新启动前请检查字幕。"
    )
    static let permissionNotice = AppText.localized(
        english: "macOS may ask for permissions again after updating.", korean: "업데이트 후 macOS가 권한을 다시 요청할 수 있습니다.",
        japanese: "更新後に macOS が再度許可を求める場合があります。", chineseSimplified: "更新后 macOS 可能会再次请求权限。"
    )
    static let downloading = AppText.localized(
        english: "Downloading and verifying…", korean: "다운로드 및 검증 중…", japanese: "ダウンロードと検証中…", chineseSimplified: "正在下载和验证…"
    )
    static let downloadFailed = AppText.localized(
        english: "Couldn’t download or verify the installer.", korean: "설치 파일을 다운로드하거나 검증하지 못했습니다.",
        japanese: "インストーラーのダウンロードまたは検証に失敗しました。", chineseSimplified: "无法下载或验证安装文件。"
    )
    static let manualDownload = AppText.localized(
        english: "See the release notes for installation options.", korean: "설치 방법은 릴리즈 노트에서 확인하세요.",
        japanese: "インストール方法はリリースノートをご覧ください。", chineseSimplified: "请查看发布说明了解安装方式。"
    )
    static let install = AppText.localized(
        english: "Update and Restart", korean: "업데이트 및 재시작", japanese: "アップデートして再起動", chineseSimplified: "更新并重新启动"
    )
    static let preparing = AppText.localized(
        english: "Preparing update…", korean: "업데이트 준비 중…", japanese: "アップデートを準備中…", chineseSimplified: "正在准备更新…"
    )
    static let busy = AppText.localized(
        english: "Stop translation and finish pending tasks before restarting.",
        korean: "번역을 중지하고 진행 중인 작업을 마치면 재시작할 수 있습니다.",
        japanese: "翻訳を停止し、進行中の作業を完了してから再起動してください。",
        chineseSimplified: "请停止翻译并完成正在进行的任务，然后再重新启动。"
    )
    static let unsaved = AppText.localized(
        english: "Save any captions you need before restarting. Automatic saving is off.",
        korean: "자동 저장이 꺼져 있습니다. 필요한 자막은 재시작 전에 저장하세요.",
        japanese: "自動保存はオフです。必要な字幕を保存してから再起動してください。",
        chineseSimplified: "自动保存已关闭。请在重新启动前保存需要的字幕。"
    )
    static let installFailed = AppText.localized(
        english: "Couldn’t prepare the update. Try again or open the installer to update manually.",
        korean: "업데이트를 준비할 수 없습니다. 다시 시도하거나 설치 파일을 열어 직접 설치하세요.",
        japanese: "準備できませんでした。再試行するか、インストーラーを開いて手動で更新してください。",
        chineseSimplified: "无法准备更新。请重试或打开安装文件手动更新。"
    )
    static let signingIdentityChanged = AppText.localized(
        english: "This update uses a different signing identity (or ad-hoc signature). Replacing your certificate-signed copy may require granting Screen Recording permission again. The current app is still installed.",
        korean: "이 업데이트는 서명이 다르거나 임시(ad-hoc) 서명입니다. 인증서 서명 앱을 교체하면 화면 기록 권한을 다시 허용해야 할 수 있습니다. 아직 교체하지 않았습니다.",
        japanese: "この更新は署名が異なるかアドホック署名です。証明書署名版を置き換えると画面収録の再許可が必要になる場合があります。まだ更新していません。",
        chineseSimplified: "此更新使用了不同的签名身份（或临时签名）。替换证书签名版本后可能需要重新授予屏幕录制权限。当前应用尚未替换。"
    )
    static let keepCurrent = AppText.localized(
        english: "Keep Current Version", korean: "현재 버전 유지", japanese: "現在のバージョンを維持", chineseSimplified: "保留当前版本"
    )
    static let confirmChange = AppText.localized(
        english: "Update and Restart Anyway", korean: "이대로 업데이트 및 재시작", japanese: "このまま更新して再起動", chineseSimplified: "仍要更新并重新启动"
    )

    static func verified(_ version: String) -> String {
        AppText.localized(
            english: "Version \(version) verified", korean: "\(version) 버전 검증 완료",
            japanese: "バージョン \(version) を検証済み", chineseSimplified: "已验证版本 \(version)"
        )
    }

    static let openInstaller = AppText.localized(
        english: "Open Installer", korean: "설치 파일 열기", japanese: "インストーラーを開く", chineseSimplified: "打开安装文件"
    )
    static let openFailed = AppText.localized(
        english: "Couldn’t open the installer. You can also download it from the release notes.",
        korean: "설치 파일을 열지 못했습니다. 릴리즈 노트에서도 다운로드할 수 있습니다.",
        japanese: "インストーラーを開けませんでした。リリースノートからもダウンロードできます。", chineseSimplified: "无法打开安装文件。也可以从发布说明下载。"
    )
    static let installInstructions = AppText.localized(
        english: "The download is verified. Open the installer, quit AirTranslate, then drag the new app into Applications.",
        korean: "다운로드를 검증했습니다. 설치 파일을 열고 AirTranslate를 종료한 다음 새 앱을 응용 프로그램 폴더로 옮기세요.",
        japanese: "ダウンロードを検証しました。インストーラーを開き、AirTranslate を終了して、新しいアプリを「アプリケーション」に移動してください。",
        chineseSimplified: "下载已验证。打开安装文件，退出 AirTranslate，然后将新版应用拖入「应用程序」文件夹。"
    )
    static let releaseNotes = AppText.localized(
        english: "Release Notes", korean: "릴리즈 노트", japanese: "リリースノート", chineseSimplified: "发布说明"
    )
    static let cancel = AppText.localized(
        english: "Cancel", korean: "취소", japanese: "キャンセル", chineseSimplified: "取消"
    )

    static func installed(_ version: String) -> String {
        AppText.localized(
            english: "Installed version \(version)", korean: "현재 버전 \(version)",
            japanese: "現在のバージョン \(version)", chineseSimplified: "当前版本 \(version)"
        )
    }

    static func available(_ version: String) -> String {
        AppText.localized(
            english: "Update \(version) available", korean: "\(version) 업데이트 가능",
            japanese: "\(version) にアップデート可能", chineseSimplified: "可更新至 \(version)"
        )
    }

    static func downloadingShort(_ version: String) -> String {
        AppText.localized(
            english: "Downloading \(version)…", korean: "\(version) 다운로드 중…",
            japanese: "\(version) をダウンロード中…", chineseSimplified: "正在下载 \(version)…"
        )
    }

    static func readyToRestart(_ version: String) -> String {
        AppText.localized(
            english: "Restart for \(version)", korean: "\(version) 재시작 준비됨",
            japanese: "\(version) 再起動の準備完了", chineseSimplified: "重启以更新至 \(version)"
        )
    }

    static func installingShort(_ version: String) -> String {
        AppText.localized(
            english: "Updating to \(version)…", korean: "\(version) 설치 준비 중…",
            japanese: "\(version) を準備中…", chineseSimplified: "正在准备更新至 \(version)…"
        )
    }
}
