enum PermissionSetupCopy {
    static let title = AppText.localized(
        english: "Permissions for Current Mode", korean: "현재 모드에 필요한 권한",
        japanese: "現在のモードに必要な権限", chineseSimplified: "当前模式所需权限"
    )
    static let start = AppText.localized(
        english: "Set Up Permissions", korean: "권한 설정 시작",
        japanese: "権限設定を開始", chineseSimplified: "开始设置权限"
    )
    static let ready = AppText.localized(
        english: "Required permissions are ready", korean: "필요한 권한을 모두 확인했습니다",
        japanese: "必要な権限を確認しました", chineseSimplified: "所需权限均已就绪"
    )
    static let instruction = AppText.localized(
        english: "Respond to the macOS prompts as they appear.", korean: "macOS 승인 창이 나타나면 허용 여부를 선택하세요.",
        japanese: "macOS の確認画面が表示されたら選択してください。", chineseSimplified: "macOS 弹出提示时，请选择是否允许。"
    )
    static let screenInstruction = AppText.localized(
        english: "Allow AirTranslate under Screen & System Audio Recording. If macOS asks, quit and reopen AirTranslate.",
        korean: "‘화면 및 시스템 오디오 기록’에서 AirTranslate를 허용하세요. macOS가 요청하면 앱을 종료한 뒤 다시 여세요.",
        japanese: "「画面とシステムオーディオ録音」で AirTranslate を許可してください。macOS に求められたらアプリを開き直してください。",
        chineseSimplified: "请在“屏幕与系统音频录制”中允许 AirTranslate。若 macOS 提示，请退出并重新打开应用。"
    )

    static func checking(_ permission: String) -> String {
        AppText.localized(
            english: "Checking \(permission)…", korean: "\(permission) 권한 확인 중…",
            japanese: "\(permission)の権限を確認中…", chineseSimplified: "正在检查\(permission)权限…"
        )
    }

    static func resumeInstruction(_ permission: String) -> String {
        AppText.localized(
            english: "Allow \(permission) in System Settings, then return to AirTranslate to continue.",
            korean: "시스템 설정에서 \(permission) 권한을 허용한 뒤 AirTranslate로 돌아오면 이어서 진행합니다.",
            japanese: "システム設定で\(permission)を許可し、AirTranslate に戻ると続行します。",
            chineseSimplified: "请在系统设置中允许\(permission)，然后返回 AirTranslate 继续。"
        )
    }

    static func restricted(_ permission: String) -> String {
        AppText.localized(
            english: "Access to \(permission) is restricted by macOS.",
            korean: "macOS에서 \(permission) 권한을 제한하고 있습니다.",
            japanese: "macOS が\(permission)へのアクセスを制限しています。",
            chineseSimplified: "macOS 限制了\(permission)权限。"
        )
    }

    static let dragDropTitle = AppText.localized(
        english: "Drag AirTranslate into System Settings",
        korean: "AirTranslate를 시스템 설정으로 끌어다 놓으세요",
        japanese: "AirTranslate をシステム設定にドラッグ",
        chineseSimplified: "将 AirTranslate 拖入系统设置"
    )
    static let dragDropSubtitle = AppText.localized(
        english: "Open Screen & System Audio Recording, then drag the app icon below into the list (or use Show in Finder) and turn it on.",
        korean: "‘화면 및 시스템 오디오 기록’ 창을 연 뒤, 아래 앱 아이콘을 목록에 끌어다 놓고(또는 Finder에서 보기) 스위치를 켜세요.",
        japanese: "「画面とシステムオーディオ録音」を開き、下のアイコンを一覧にドラッグ（または Finder で表示）してオンにします。",
        chineseSimplified: "打开“屏幕与系统音频录制”，将下方应用图标拖入列表（或在访达中显示）并开启开关。"
    )
    static let dragMePill = AppText.localized(
        english: "Drag me", korean: "끌어서 놓기",
        japanese: "ドラッグ", chineseSimplified: "拖动此处"
    )
    static let dropHereSlot = AppText.localized(
        english: "Drop AirTranslate here", korean: "여기에 놓기",
        japanese: "ここにドロップ", chineseSimplified: "拖放到此处"
    )
    static let mockSettingsTitle = AppText.localized(
        english: "Screen & System Audio Recording", korean: "화면 및 시스템 오디오 기록",
        japanese: "画面とシステムオーディオ録音", chineseSimplified: "屏幕与系统音频录制"
    )
    static let mockSettingsHint = AppText.localized(
        english: "Click to open this pane", korean: "클릭해서 설정 열기",
        japanese: "クリックして開く", chineseSimplified: "点击打开设置"
    )
    static let stepOpenSettings = AppText.localized(
        english: "1. Open System Settings", korean: "1. 시스템 설정 열기",
        japanese: "1. システム設定を開く", chineseSimplified: "1. 打开系统设置"
    )
    static let stepShowInFinder = AppText.localized(
        english: "Show in Finder", korean: "Finder에서 보기",
        japanese: "Finder で表示", chineseSimplified: "在访达中显示"
    )
    static let stepRelaunch = AppText.localized(
        english: "Relaunch", korean: "앱 재실행",
        japanese: "再起動", chineseSimplified: "重新启动"
    )
    static let guideDisclosureTitle = AppText.localized(
        english: "Drag-and-drop guide & signing status",
        korean: "드래그 앤 드랍 권한 안내 및 서명 상태",
        japanese: "ドラッグガイドと署名状態",
        chineseSimplified: "拖放权限指南与签名状态"
    )
    static let dragIconAccessibilityHint = AppText.localized(
        english: "Drag this AirTranslate app icon into System Settings → Screen & System Audio Recording. For keyboard access, use Show in Finder.",
        korean: "이 AirTranslate 아이콘을 시스템 설정 → 화면 및 시스템 오디오 기록 목록에 끌어다 놓으세요. 키보드를 쓰려면 ‘Finder에서 보기’를 누르세요.",
        japanese: "このアイコンをシステム設定の「画面とシステムオーディオ録音」にドラッグしてください。キーボード操作では「Finder で表示」を使えます。",
        chineseSimplified: "将此 AirTranslate 图标拖到系统设置 → 屏幕与系统音频录制列表中。键盘用户可使用“在访达中显示”。"
    )
    static let signingPersistentTitle = AppText.localized(
        english: "Certificate-signed · Permissions persist across updates",
        korean: "인증서 서명됨 · 업데이트 후 권한 유지",
        japanese: "証明書署名済み・更新後も権限を維持",
        chineseSimplified: "已证书签名 · 更新后保留权限"
    )
    static let signingAdHocTitle = AppText.localized(
        english: "Ad-hoc signed · Updates may ask for permissions again",
        korean: "임시 서명(ad-hoc) · 업데이트 시 권한 재승인 필요",
        japanese: "アドホック署名・更新時に再許可が必要な場合があります",
        chineseSimplified: "临时签名（ad-hoc）· 更新时可能需要重新授权"
    )
    static let signingUnknownTitle = AppText.localized(
        english: "Signing status unavailable",
        korean: "서명 상태를 확인할 수 없습니다",
        japanese: "署名状態を確認できません",
        chineseSimplified: "无法确认签名状态"
    )
    static let mountedVolumeWarning = AppText.localized(
        english: "Running from a disk image. Copy AirTranslate to Applications before granting permissions.",
        korean: "디스크 이미지(/Volumes)에서 실행 중입니다. 권한 설정 전에 응용 프로그램 폴더로 먼저 옮기세요.",
        japanese: "ディスクイメージから実行中です。権限設定の前に「アプリケーション」へ移動してください。",
        chineseSimplified: "正在从磁盘映像运行。授权前请先将 AirTranslate 移至“应用程序”文件夹。"
    )
    static let dragStatusActive = AppText.localized(
        english: "Drop into System Settings → Screen & System Audio Recording",
        korean: "시스템 설정 → 화면 및 시스템 오디오 기록 목록에 놓으세요",
        japanese: "システム設定 → 画面とシステムオーディオ録音にドロップ",
        chineseSimplified: "请松开至系统设置 → 屏幕与系统音频录制"
    )
}
