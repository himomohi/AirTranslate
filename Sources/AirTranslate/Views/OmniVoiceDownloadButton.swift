import SwiftUI

struct OmniVoiceDownloadButton: View {
    let session: TranslationSessionStore

    var body: some View {
        Button {
            Task { await session.installOmniVoice() }
        } label: {
            if session.isOmniVoiceInstalling {
                ProgressView().controlSize(.small)
                    .accessibilityLabel(OmniVoiceCopy.installing)
            } else {
                Text(OmniVoiceCopy.download)
            }
        }
        .disabled(session.isOmniVoiceInstalling)
        .help(OmniVoiceCopy.detail)
        .accessibilityIdentifier("downloadOmniVoice")
    }
}

enum OmniVoiceCopy {
    static let download = AppText.localized(
        english: "Download OmniVoice (1.45 GB)", korean: "OmniVoice 다운로드 (1.45 GB)",
        japanese: "OmniVoiceをダウンロード (1.45 GB)", chineseSimplified: "下载 OmniVoice（1.45 GB）"
    )
    static let installing = AppText.localized(
        english: "Preparing OmniVoice", korean: "OmniVoice 준비 중",
        japanese: "OmniVoiceを準備中", chineseSimplified: "正在准备 OmniVoice"
    )
    static let installed = AppText.localized(
        english: "OmniVoice installed", korean: "OmniVoice 설치됨",
        japanese: "OmniVoiceをインストール済み", chineseSimplified: "已安装 OmniVoice"
    )
    static let detail = AppText.localized(
        english: "Offline speech in Vietnamese and other languages. Model weights are licensed for noncommercial use.",
        korean: "베트남어 등 여러 언어를 오프라인으로 읽어 줍니다. 모델은 비상업적 용도로 제공됩니다.",
        japanese: "ベトナム語などの言語をオフラインで読み上げます。モデルの重みは非商用利用向けです。",
        chineseSimplified: "离线朗读越南语等语言。模型权重仅限非商业用途。"
    )
}
