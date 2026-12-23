# AirTranslate 1.28.1

**First-principles reliability patch for call audio capture, speaker fallback, and caption save/clear/replay.** Update directly via **AirTranslate > Check for Updates…** or the bottom-left version badge on 1.27.2–1.28.0, or [download the DMG](https://github.com/himomohi/AirTranslate/releases/download/v1.28.1/AirTranslate-1.28.1.dmg).

## Fixed

- **Audio tap lifecycle safety:** `ProcessTapAudioCapture` now cleans up timers, listeners, and Core Audio objects on `deinit` even without an explicit `stop()`, and stores/removes route-change listeners only when `OSStatus == noErr`.
- **Clean speaker unplug fallback:** Both `OpenAIRealtimeAudioOutput` and `TranslatedSpeechOutput` (`SpeechDevicePlayer`) keep `outputDeviceUID` as the single source of truth and re-resolve it on `.AVAudioEngineConfigurationChange` so unplugging an external speaker falls back cleanly to System Default instead of dropping playback.
- **Caption save, clear, and replay invariants:** Clearing captions immediately cancels active or queued replay; saving excludes cancelled placeholders across all engines and rolls back already-written files if a second file write fails; replay uses a generation guard, deleted-line check, and 120-second wait ceiling to prevent stale clearing or muted live dubbing.

## 한국어 안내

**통화 오디오 탭 수명주기, 스피커 분리 시 폴백, 자막 저장·지우기·다시 듣기 불변식**을 보강한 `1.28.1` 안정화 패치입니다. `1.27.2`~`1.28.0` 사용자는 메뉴 막대의 **AirTranslate > 업데이트 확인…** 또는 왼쪽 아래 버전 배지에서 바로 업데이트할 수 있습니다.

- **오디오 탭 안전 정리**: `ProcessTapAudioCapture`에 `deinit` 정리 로직을 추가하고, 경로 변경 리스너 등록 시 `OSStatus == noErr`인 항목만 보관·해제합니다.
- **스피커 분리 자동 폴백**: `OpenAIRealtimeAudioOutput`과 `TranslatedSpeechOutput`이 구성 변경(`.AVAudioEngineConfigurationChange`) 시 `outputDeviceUID`를 재해석해 외장 스피커가 분리되어도 재생 중단 없이 시스템 기본값으로 전환합니다.
- **자막 저장·지우기·다시 듣기 보호**: 화면 지우기 시 진행·대기 중 다시 듣기를 즉시 취소하고, 저장 시 취소 문구 제외 통일 및 두 번째 파일 쓰기 실패 시 롤백, 다시 듣기 세대(`replayGeneration`) 가드·삭제 줄 확인·120초 대기 상한을 적용했습니다.

## Downloads

Requires macOS 26 or later. This open-source build is ad-hoc signed and has not been notarized by Apple. macOS may ask for approval or permissions again after an update. See the [installation guide](https://github.com/himomohi/AirTranslate/blob/master/docs/GETTING-STARTED.md).

- [Latest stable DMG](https://github.com/himomohi/AirTranslate/releases/latest/download/AirTranslate.dmg)
- [AirTranslate 1.28.1 DMG](https://github.com/himomohi/AirTranslate/releases/download/v1.28.1/AirTranslate-1.28.1.dmg)
- [AirTranslate 1.28.1 ZIP](https://github.com/himomohi/AirTranslate/releases/download/v1.28.1/AirTranslate-1.28.1.zip)
- [Version 1.28.1 release](https://github.com/himomohi/AirTranslate/releases/tag/v1.28.1)
- [AirTranslate repository](https://github.com/himomohi/AirTranslate)

Version **1.28.1 / build 1281**.
