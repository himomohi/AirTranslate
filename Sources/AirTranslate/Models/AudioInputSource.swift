import Foundation

enum AudioInputSource: String, CaseIterable, Identifiable {
    case systemAudio
    case microphone
    /// Mac audio and the microphone at once, each transcribed on its own and labeled
    /// "Others" and "You", for a meeting transcript.
    case meeting

    var id: String { rawValue }

    var title: String {
        switch self {
        case .systemAudio:
            AppText.systemAudioInput
        case .microphone:
            AppText.microphoneInput
        case .meeting:
            AppText.meetingInput
        }
    }

    var systemImage: String {
        switch self {
        case .systemAudio: "speaker.wave.2.fill"
        case .microphone: "mic.fill"
        case .meeting: "person.2.wave.2.fill"
        }
    }

    /// Whether the main pipeline listens to Mac audio (Meeting puts the microphone on a second pipeline).
    var capturesSystemAudio: Bool { self != .microphone }

    /// Whether any pipeline listens to the microphone.
    var usesMicrophone: Bool { self != .systemAudio }
}

/// Who spoke a line of a meeting transcript.
enum MeetingSpeakerRole: String, Equatable, Sendable {
    /// Heard on the microphone.
    case me
    /// Heard in Mac audio.
    case others

    var title: String {
        switch self {
        case .me: AppText.meetingSpeakerMe
        case .others: AppText.meetingSpeakerOthers
        }
    }
}
