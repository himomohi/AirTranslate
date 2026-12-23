# AirTranslate 1.28.0

**Call audio capture, speaker output selection, and caption board actions.** If you are on 1.27.2–1.27.4, update directly via **AirTranslate > Check for Updates…** or the bottom-left version badge. On 1.27.1 or earlier, [download the DMG](https://github.com/himomohi/AirTranslate/releases/download/v1.28.0/AirTranslate-1.28.0.dmg), quit AirTranslate, and drag the new app into Applications.

## Highlights

- **Opt-in System-Wide Audio Tap (Includes Calls):** Enable in **Settings > Audio** (off by default) to capture FaceTime and iPhone calls answered on this Mac alongside regular Mac audio, excluding AirTranslate’s own sound. Because this is a system-wide tap, captured audio may be sent to a selected cloud engine when one is enabled. Includes `OSStatus`-verified process-list listener retry hardening. (Thanks @hanknano, [#30](https://github.com/himomohi/AirTranslate/issues/30) / [#31](https://github.com/himomohi/AirTranslate/pull/31))
- **Speaker output device picker:** Choose **System Default** or any connected output device in **Settings > Output > Speaker** for Apple, Gemini TTS, MAI Voice, and OpenAI realtime speech outputs, with automatic fallback when disconnected. (Thanks @kwanLeeFrmVi, [#25](https://github.com/himomohi/AirTranslate/pull/25) / [#32](https://github.com/himomohi/AirTranslate/pull/32))
- **Save, Clear, and Replay on the caption board:** Save the visible transcript, clear the board (keeping saved files intact), or replay any finalized translation card in a single click. The Save/Clear bar sits cleanly above the scrolling caption feed so it never overlaps card controls, and replay clears automatically when playback finishes.
- **Reliability fixes:** Gemini TTS reads WAV audio from Interactions API `steps[].content[]` (with `output_audio` fallback), Apple Mode recovers untranslated lines when the queue goes idle, and Gemini Live bounds long-session updates while keeping earlier fragments for export.

![AirTranslate 1.28.0 call audio, speaker choice, and caption actions](https://raw.githubusercontent.com/himomohi/AirTranslate/v1.28.0/docs/assets/airtranslate-1.28.0-before-after.png)

## 한국어 안내

**통화 오디오 캡처(옵트인), 출력 스피커 선택, 자막 보드 저장·지우기·다시 듣기**를 담은 `1.28.0` 업데이트입니다. `1.27.2`~`1.27.4` 사용자는 메뉴 막대의 **AirTranslate > 업데이트 확인…** 또는 왼쪽 아래 버전 배지에서 바로 업데이트할 수 있습니다.

- **시스템 전체 오디오 캡처(통화 포함)**: **설정 > 오디오**에서 기본 꺼짐 상태로 제공되며, 켜면 일반 PC 소리에서 누락되는 FaceTime·iPhone Mac 통화까지 캡처합니다(AirTranslate 자체 소리 제외). 클라우드 엔진 사용 시 캡처된 오디오가 전송될 수 있습니다. (`@hanknano` 기여, [#30](https://github.com/himomohi/AirTranslate/issues/30) / [#31](https://github.com/himomohi/AirTranslate/pull/31))
- **스피커 선택**: **설정 > 출력 > 스피커**에서 Apple, Gemini TTS, MAI Voice, OpenAI 실시간 번역 음성을 보낼 출력 장치를 직접 선택할 수 있습니다. (`@kwanLeeFrmVi` 기여, [#25](https://github.com/himomohi/AirTranslate/pull/25) / [#32](https://github.com/himomohi/AirTranslate/pull/32))
- **자막 저장 · 지우기 · 다시 듣기**: 자막 보드 상단의 아이콘으로 현재 자막을 저장하거나 화면을 비우고, 확정된 번역 카드의 **다시 듣기** 버튼으로 음성을 다시 재생할 수 있습니다. 실앱 검수 중 확인된 첫 카드 버튼 겹침을 수정해 버튼 바를 스크롤 영역 위로 깔끔하게 배치했습니다.
- **안정성 수정**: Gemini TTS `steps[].content[]` WAV 추출 복구, Apple 미번역 줄 복구, Gemini Live 장시간 자막 4,000바이트 롤오버를 반영했습니다.

## Downloads

Requires macOS 26 or later. This open-source build is ad-hoc signed and has not been notarized by Apple. macOS may ask for approval or permissions again after an update. See the [installation guide](https://github.com/himomohi/AirTranslate/blob/master/docs/GETTING-STARTED.md).

- [Latest stable DMG](https://github.com/himomohi/AirTranslate/releases/latest/download/AirTranslate.dmg)
- [AirTranslate 1.28.0 DMG](https://github.com/himomohi/AirTranslate/releases/download/v1.28.0/AirTranslate-1.28.0.dmg)
- [AirTranslate 1.28.0 ZIP](https://github.com/himomohi/AirTranslate/releases/download/v1.28.0/AirTranslate-1.28.0.zip)
- [Version 1.28.0 release](https://github.com/himomohi/AirTranslate/releases/tag/v1.28.0)
- [AirTranslate repository](https://github.com/himomohi/AirTranslate)

Version **1.28.0 / build 1280**.
