import AVFAudio
import CoreAudio
import Foundation

/// Lists the Mac's output devices through Core Audio.
enum SpeechOutputDeviceCatalog {
    /// System Default, every connected output device, and the selected speaker even
    /// while it is disconnected (so Settings can show it as not connected).
    static func availableOutputDevices(selectedID: String, selectedName: String) -> [SpeechOutputDevice] {
        var devices = connectedOutputDevices()
            .map { SpeechOutputDevice(id: $0.uid, name: $0.name, isConnected: true) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        if selectedID != SpeechOutputDevice.systemDefaultID, !devices.contains(where: { $0.id == selectedID }) {
            devices.append(SpeechOutputDevice(id: selectedID, name: selectedName, isConnected: false))
        }
        return [.systemDefault] + devices
    }

    /// The Core Audio device for `uid`, if it is connected and has output channels.
    static func deviceID(forUID uid: String) -> AudioDeviceID? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyTranslateUIDToDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var deviceID = AudioDeviceID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        let status = withUnsafePointer(to: uid as CFString) { qualifier in
            AudioObjectGetPropertyData(
                AudioObjectID(kAudioObjectSystemObject), &address,
                UInt32(MemoryLayout<CFString>.size), qualifier, &size, &deviceID
            )
        }
        // UID 변환을 지원하지 않는 환경에서는 기존 목록 조회를 유지한다.
        guard status == noErr, size == MemoryLayout<AudioDeviceID>.size else {
            return connectedOutputDevices().first { $0.uid == uid }?.id
        }
        // 미연결 UID도 noErr로 반환될 수 있고, 입력 전용 장치에도 UID가 있다.
        guard deviceID != kAudioObjectUnknown, hasOutputChannels(deviceID) else { return nil }
        return deviceID
    }

    static func connectedOutputDevices() -> [(id: AudioDeviceID, uid: String, name: String)] {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size) == noErr
        else { return [] }
        var ids = [AudioDeviceID](repeating: 0, count: Int(size) / MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &ids) == noErr
        else { return [] }
        return ids.compactMap { id in
            guard hasOutputChannels(id),
                  let uid = stringProperty(kAudioDevicePropertyDeviceUID, of: id),
                  let name = stringProperty(kAudioObjectPropertyName, of: id) else { return nil }
            return (id, uid, name)
        }
    }

    private static func hasOutputChannels(_ id: AudioDeviceID) -> Bool {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyStreamConfiguration,
            mScope: kAudioObjectPropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(id, &address, 0, nil, &size) == noErr, size > 0 else { return false }
        let raw = UnsafeMutableRawPointer.allocate(byteCount: Int(size), alignment: MemoryLayout<AudioBufferList>.alignment)
        defer { raw.deallocate() }
        guard AudioObjectGetPropertyData(id, &address, 0, nil, &size, raw) == noErr else { return false }
        let buffers = UnsafeMutableAudioBufferListPointer(raw.assumingMemoryBound(to: AudioBufferList.self))
        return buffers.contains { $0.mNumberChannels > 0 }
    }

    private static func stringProperty(_ selector: AudioObjectPropertySelector, of id: AudioDeviceID) -> String? {
        var address = AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(id, &address, 0, nil, &size, &value) == noErr,
              let string = value?.takeRetainedValue() else { return nil }
        return string as String
    }
}

/// A clip that is ready for transport controls after its route has been verified.
@MainActor
protocol PreparedSpeechClip: AnyObject {
    var volume: Float { get set }
    var isPlaying: Bool { get }
    func play() -> Bool
    func stop()
    func clearDelegate()
}

extension AVAudioPlayer: PreparedSpeechClip {
    func clearDelegate() { delegate = nil }
}

/// A disconnected selection resolves to nil before playback. A resolved device
/// that rejects assignment must never silently fall back to another speaker.
enum SpeechOutputRoute {
    enum Failure: Error { case wrongDevice, preparationFailed }

    static func verify<ID: Equatable>(_ requested: ID?, actual: @autoclosure () -> ID?) throws {
        if let requested, actual() != requested { throw Failure.wrongDevice }
    }

    static func start(_ engine: AVAudioEngine, on device: AudioDeviceID?) throws {
        if !engine.isRunning {
            if let device { try engine.outputNode.auAudioUnit.setDeviceID(device) }
            try engine.start()
        }
        try verify(device, actual: engine.outputNode.auAudioUnit.deviceID)
    }

    static func prepare(_ player: AVAudioPlayer, on uid: String?) throws {
        let connected = uid.flatMap { SpeechOutputDeviceCatalog.deviceID(forUID: $0) == nil ? nil : $0 }
        if let connected { player.currentDevice = connected }
        guard player.prepareToPlay() else { throw Failure.preparationFailed }
        try verify(connected, actual: player.currentDevice)
    }
}
