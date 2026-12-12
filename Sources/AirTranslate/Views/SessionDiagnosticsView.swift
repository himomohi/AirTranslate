import AppKit
import SwiftUI

struct SessionDiagnosticsView: View {
    let timing: LiveCaptionTiming

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(DiagnosticsCopy.title, systemImage: "stopwatch")
                .font(.headline)
            row(DiagnosticsCopy.source, timing.sourceMS)
            row(DiagnosticsCopy.translation, timing.translationMS)
            row(DiagnosticsCopy.queue, timing.firstQueueMS)
            Divider()
            Text(DiagnosticsCopy.note)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(width: 320)
        .accessibilityIdentifier("sessionTimingDetails")
    }

    private func row(_ label: String, _ milliseconds: Double?) -> some View {
        HStack {
            Text(label)
            Spacer()
            Text(milliseconds.map { $0.formatted(.number.precision(.fractionLength(1))) + " ms" } ?? "—")
                .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}

struct CaptureDiagnosticsView: View {
    let session: TranslationSessionStore
    private static let version = RunningAppVersion.current().summary ?? "AirTranslate"

    var body: some View {
        SettingsControlRow(
            title: DiagnosticsCopy.app + " · " + Self.version,
            detail: Bundle.main.bundleURL.path.hasPrefix("/Volumes/") ? DiagnosticsCopy.diskImage : DiagnosticsCopy.locate,
            systemImage: "app.dashed",
            detailLineLimit: nil
        ) {
            Button(DiagnosticsCopy.finder) {
                NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
            }
            .accessibilityIdentifier("revealRunningApp")
        }
        SettingsControlRow(
            title: session.audioInputSource.title,
            detail: inputStatus,
            systemImage: "waveform",
            detailLineLimit: nil
        ) {
            Image(systemName: "waveform.path")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
        }
        .accessibilityIdentifier("captureInputDiagnosis")
    }

    private var inputStatus: String {
        switch session.captureControlState.phase {
        case .idle: return DiagnosticsCopy.idle
        case .paused: return AppText.paused
        case .starting, .finishing, .reconnecting: return session.statusMessage
        case .running:
            guard session.captionTiming.receivedSamples else { return DiagnosticsCopy.waiting }
            guard let level = session.latestAudioLevel, level.isFinite else { return DiagnosticsCopy.unknownLevel }
            if level < -55 {
                return session.audioInputSource == .microphone ? DiagnosticsCopy.quietMic : DiagnosticsCopy.quietMac
            }
            return DiagnosticsCopy.signal
        }
    }
}

enum DiagnosticsCopy {
    static let title = AppText.localized(english: "Session latency", korean: "세션 지연 시간", japanese: "セッションの遅延", chineseSimplified: "会话延迟")
    static let source = AppText.localized(english: "First caption", korean: "첫 원문", japanese: "最初の字幕", chineseSimplified: "首条原文")
    static let translation = AppText.localized(english: "First translation", korean: "첫 번역", japanese: "最初の翻訳", chineseSimplified: "首条译文")
    static let queue = AppText.localized(english: "First translation queue", korean: "첫 번역 대기열", japanese: "初回の翻訳待ち", chineseSimplified: "首次翻译排队")
    static let note = AppText.localized(
        english: "Time from the first audible input (−55 dB) to the first text, including previews. Queue time is measured separately. A dash means no measurement.",
        korean: "첫 소리(−55 dB 이상)부터 임시 자막을 포함한 첫 표시까지의 시간입니다. 대기열은 요청부터 번역 시작까지 별도로 측정합니다. — 는 미측정입니다.",
        japanese: "最初の音声（−55 dB以上）からプレビューを含む初回表示までの時間です。翻訳の待ち時間は別に計測します。— は未計測です。",
        chineseSimplified: "从首次检测到声音（≥ −55 dB）到首次显示文字，含预览。排队时间单独计算。— 表示未测量。"
    )
    static let app = AppText.localized(english: "Running copy", korean: "실행 중인 앱", japanese: "実行中のアプリ", chineseSimplified: "运行中的应用")
    static let finder = AppText.localized(english: "Show in Finder", korean: "Finder에서 보기", japanese: "Finder で表示", chineseSimplified: "在访达中显示")
    static let locate = AppText.localized(
        english: "If access is still blocked, check that macOS allows this copy, then reopen it.",
        korean: "허용했는데도 차단되면 이 앱 사본에 권한을 줬는지 확인한 뒤 다시 여세요.",
        japanese: "許可しても使えない場合は、このアプリに権限があるか確認して開き直してください。",
        chineseSimplified: "若仍被阻止，请确认已授权此副本，然后重新打开。"
    )
    static let diskImage = AppText.localized(
        english: "Running from a mounted volume. Copy the app to Applications and check permissions for that copy.",
        korean: "마운트된 볼륨에서 실행 중입니다. 응용 프로그램 폴더에 복사한 뒤 그 앱의 권한을 확인하세요.",
        japanese: "マウントされたボリュームから実行中です。アプリケーションにコピーし、その権限を確認してください。",
        chineseSimplified: "正从已挂载的卷运行。请复制到“应用程序”并检查该副本的权限。"
    )
    static let idle = AppText.localized(english: "Start capture to check the signal.", korean: "캡처를 시작하면 입력 신호를 확인할 수 있습니다.", japanese: "キャプチャを開始して入力を確認します。", chineseSimplified: "开始采集后可检查输入信号。")
    static let waiting = AppText.localized(english: "Waiting for the first audio sample.", korean: "첫 오디오 샘플을 기다리는 중입니다.", japanese: "最初の音声サンプルを待っています。", chineseSimplified: "正在等待首个音频样本。")
    static let unknownLevel = AppText.localized(english: "Receiving audio. Level unavailable.", korean: "오디오 수신 중입니다. 음량은 아직 확인되지 않았습니다.", japanese: "音声を受信中です。音量は不明です。", chineseSimplified: "正在接收音频，音量未知。")
    static let quietMic = AppText.localized(english: "Quiet input. Check the microphone and input level.", korean: "입력이 작습니다. 마이크와 입력 음량을 확인하세요.", japanese: "入力が小さいため、マイクと入力音量を確認してください。", chineseSimplified: "输入音量低，请检查麦克风和输入音量。")
    static let quietMac = AppText.localized(english: "Quiet input. Play audio on this Mac.", korean: "무음에 가깝습니다. Mac에서 오디오를 재생하세요.", japanese: "ほぼ無音です。Mac で音声を再生してください。", chineseSimplified: "几乎无声，请在 Mac 上播放音频。")
    static let signal = AppText.localized(english: "Audio signal detected.", korean: "오디오 신호가 감지됐습니다.", japanese: "音声信号を検出しました。", chineseSimplified: "已检测到音频信号。")
}
