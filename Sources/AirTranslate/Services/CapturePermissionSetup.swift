import AVFoundation
import CoreGraphics
import Observation
import Speech

enum CapturePermissionStatus: Equatable {
    case allowed, notGranted, denied, restricted, notDetermined, unknown

    static func read(_ pane: PrivacySettingsPane) -> Self {
        switch pane {
        case .screenRecording:
            return CGPreflightScreenCaptureAccess() ? .allowed : .notGranted
        case .microphone:
            switch AVCaptureDevice.authorizationStatus(for: .audio) {
            case .authorized: return .allowed
            case .denied: return .denied
            case .restricted: return .restricted
            case .notDetermined: return .notDetermined
            @unknown default: return .unknown
            }
        case .speechRecognition:
            switch SFSpeechRecognizer.authorizationStatus() {
            case .authorized: return .allowed
            case .denied: return .denied
            case .restricted: return .restricted
            case .notDetermined: return .notDetermined
            @unknown default: return .unknown
            }
        }
    }
}

// 승인 결과는 저장하지 않는다. macOS의 현재 결정이 미정일 때만 진행 중인 요청을 공유한다.
@MainActor
final class SpeechRecognitionAccess {
    static let shared = SpeechRecognitionAccess()
    private var pending: Task<Bool, Never>?

    // TCC 완료 핸들러는 백그라운드 XPC 큐에서 실행되므로 MainActor 격리를 전파하지 않는다.
    nonisolated static func requestSystemAuthorization(
        _ request: @Sendable (@escaping @Sendable (SFSpeechRecognizerAuthorizationStatus) -> Void) -> Void = {
            SFSpeechRecognizer.requestAuthorization($0)
        }
    ) async -> Bool {
        await withCheckedContinuation { continuation in
            request { result in
                continuation.resume(returning: result == .authorized)
            }
        }
    }

    func authorize(
        status: () -> CapturePermissionStatus = { CapturePermissionStatus.read(.speechRecognition) },
        request: @escaping @MainActor () async -> Bool = { await SpeechRecognitionAccess.requestSystemAuthorization() }
    ) async -> Bool {
        switch status() {
        case .allowed: return true
        case .denied, .restricted, .notGranted, .unknown: return false
        case .notDetermined:
            if let pending { return await pending.value }
            let task = Task { await request() }
            pending = task
            defer { pending = nil }
            return await task.value
        }
    }
}

@MainActor
@Observable
final class CapturePermissionSetup {
    enum RequestResult: Equatable {
        case allowed, approvalNeeded, settingsRequired, restricted
    }

    enum State: Equatable {
        case idle
        case requesting(PrivacySettingsPane)
        case waiting(PrivacySettingsPane, RequestResult)
        case ready

        var isRequesting: Bool {
            if case .requesting = self { return true }
            return false
        }
    }

    private var plan: [PrivacySettingsPane] = []
    private var state: State = .idle

    var isRequesting: Bool { state.isRequesting }

    static func steps(usesMicrophone: Bool, usesAppleSpeech: Bool) -> [PrivacySettingsPane] {
        // 화면 기록은 macOS에서 앱 재실행이 필요한 경우가 있어 마지막에 요청한다.
        let input: PrivacySettingsPane = usesMicrophone ? .microphone : .screenRecording
        guard usesAppleSpeech else { return [input] }
        return usesMicrophone ? [.microphone, .speechRecognition] : [.speechRecognition, .screenRecording]
    }

    /// Meeting needs the microphone and Screen Recording (for Mac audio), Screen Recording last.
    static func steps(for source: AudioInputSource, usesAppleSpeech: Bool) -> [PrivacySettingsPane] {
        guard source == .meeting else {
            return steps(usesMicrophone: source == .microphone, usesAppleSpeech: usesAppleSpeech)
        }
        return [.microphone] + (usesAppleSpeech ? [.speechRecognition] : []) + [.screenRecording]
    }

    func state(for steps: [PrivacySettingsPane]) -> State {
        steps == plan ? state : .idle
    }

    func canResume(
        steps: [PrivacySettingsPane],
        isAllowed: (PrivacySettingsPane) -> Bool
    ) -> Bool {
        guard case .waiting(let pane, let result) = state(for: steps),
              result != .restricted else { return false }
        return isAllowed(pane)
    }

    func run(
        steps: [PrivacySettingsPane],
        isCurrent: () -> Bool,
        request: (PrivacySettingsPane) async -> RequestResult
    ) async -> PrivacySettingsPane? {
        guard !isRequesting else { return nil }
        plan = steps
        for pane in steps {
            guard isCurrent(), !Task.isCancelled else {
                state = .idle
                return nil
            }
            state = .requesting(pane)
            let result = await request(pane)
            guard isCurrent(), !Task.isCancelled else {
                state = .idle
                return nil
            }
            guard result == .allowed else {
                state = .waiting(pane, result)
                return result == .settingsRequired ? pane : nil
            }
        }
        state = .ready
        return nil
    }

    func dismissPendingSetup() {
        if !isRequesting { state = .idle }
    }
}
