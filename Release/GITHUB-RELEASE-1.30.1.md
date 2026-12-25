# AirTranslate 1.30.1

**Performance and reliability patch reducing repeated Core Audio speaker lookups during translated speech playback and coalescing Mistral Voxtral realtime partial caption updates.** Update directly via **AirTranslate > Check for Updates…** or the bottom-left version badge, or [download the DMG](https://github.com/himomohi/AirTranslate/releases/download/v1.30.1/AirTranslate-1.30.1.dmg).

## Changed

- **Direct speaker UID resolution & route reuse:** `SpeechOutputDeviceCatalog.deviceID(forUID:)` now resolves connected output devices directly via `kAudioHardwarePropertyTranslateUIDToDevice` (with output-channel verification and enumeration fallback), and `SpeechDevicePlayer.preparePlaybackRoute(uid:)` reuses the resolved device ID while the selected speaker UID is unchanged—refreshing on Core Audio device-list changes, audio engine configuration changes, `stop()`, or playback failure while preserving automatic System Default fallback when unplugged.
- **Mistral Voxtral realtime partial coalescing & incremental trimming:** `MistralTranscriptLedger` now tracks leading/trailing whitespace incrementally per delta while keeping the 1 MiB raw byte backlog cap. Partial deliveries are decoupled from the WebSocket receive loop: the first valid partial appears immediately, rapid follow-up partials coalesce on a 50 ms cadence with a trailing flush during silence, and `transcription.done` cancels pending partial flushes, waits for any in-flight partial, and commits the authoritative final text on the same `itemID`. `TranslationSessionStore` also skips redundant non-final redraws when text and language are unchanged.
- **Verification & benchmarks:** Added regression coverage in `SpeechOutputRoutingTests`, `MistralRealtimeTranscriberTests`, and `MistralSessionTests`, plus opt-in `SpeechStreamingBenchmarks` (`AIRTRANSLATE_STREAM_BENCH=1`) and documentation in `docs/speech-streaming-performance.md`.

## 한국어 안내

**번역 음성 재생 중 반복되던 Core Audio 스피커 장치 조회를 줄이고, Mistral Voxtral 실시간 부분 자막 갱신을 병합·최적화한 `1.30.1` 성능 개선 패치입니다.** 메뉴 막대의 **AirTranslate > 업데이트 확인…** 또는 왼쪽 아래 버전 배지에서 바로 업데이트할 수 있습니다.

- **번역 음성 스피커 경로 재사용 및 직접 UID 조회**: `SpeechOutputDeviceCatalog.deviceID(forUID:)`가 `kAudioHardwarePropertyTranslateUIDToDevice`로 출력 장치를 직접 조회하고(실패 시 기존 목록 열거로 폴백), `SpeechDevicePlayer.preparePlaybackRoute(uid:)`는 선택한 스피커 UID가 유지되는 동안 직전 장치 ID를 재사용합니다. 장치 목록 변경·오디오 엔진 재구성·정지·재생 실패 시에만 다시 확인하며, 분리 시 시스템 기본 출력 폴백과 선택 UID 유지 동작은 그대로 보존합니다.
- **Mistral 실시간 부분 자막 병합 및 점진적 공백 처리**: `MistralTranscriptLedger`가 매 델타마다 전체 문자열을 다시 다듬지 않고 새 조각 경계만 처리하며(생략된 공백 포함 1 MiB 상한 유지), 수신 루프에서 부분 콜백을 분리해 첫 유효 가설은 즉시 전달하고 후속 부분 자막은 50ms 간격으로 최신 상태만 병합합니다. `transcription.done`은 예약된 가설을 취소하고 진행 중 콜백만 끝낸 뒤 같은 `itemID`의 최종문으로 교체하며, `TranslationSessionStore`는 원문과 언어가 같은 비최종 중복 갱신을 건너뜁니다.
- **회귀 테스트 및 벤치마크**: 라우팅·병합 회귀 테스트와 선택형 `SpeechStreamingBenchmarks`(`AIRTRANSLATE_STREAM_BENCH=1`), 측정 문서(`docs/speech-streaming-performance.md`)를 추가했습니다.

## Downloads

Requires macOS 26 or later. This open-source build is ad-hoc signed and has not been notarized by Apple. macOS may ask for approval or permissions again after an update. See the [installation guide](https://github.com/himomohi/AirTranslate/blob/master/docs/GETTING-STARTED.md).

- [Latest stable DMG](https://github.com/himomohi/AirTranslate/releases/latest/download/AirTranslate.dmg)
- [AirTranslate 1.30.1 DMG](https://github.com/himomohi/AirTranslate/releases/download/v1.30.1/AirTranslate-1.30.1.dmg)
- [AirTranslate 1.30.1 ZIP](https://github.com/himomohi/AirTranslate/releases/download/v1.30.1/AirTranslate-1.30.1.zip)
- [Version 1.30.1 release](https://github.com/himomohi/AirTranslate/releases/tag/v1.30.1)
- [AirTranslate repository](https://github.com/himomohi/AirTranslate)

Version **1.30.1 / build 1301**.
