# AirTranslate 1.30.0

**Fixes OpenAI `gpt-live-transcribe` ([#33](https://github.com/himomohi/AirTranslate/issues/33)) and introduces the redesigned OpenAI Studio settings panel with `gpt-transcribe`, Semantic/Server VAD, streaming delay, source-aware noise reduction, and graceful draining.** Thanks to `@manuch1176` for reproducing the `turn_detection` rejection live! Update directly via **AirTranslate > Check for Updates…** or the bottom-left version badge, or [download the DMG](https://github.com/himomohi/AirTranslate/releases/download/v1.30.0/AirTranslate-1.30.0.dmg).

![AirTranslate 1.30.0 Before and After](https://github.com/himomohi/AirTranslate/releases/download/v1.30.0/airtranslate-1.30.0-before-after.png)

## Fixed

- **Issue [#33](https://github.com/himomohi/AirTranslate/issues/33) (`gpt-live-transcribe`):** Encodes `"turn_detection": null` while preserving `delay: "low"` (OpenAI rejects `server_vad` / `semantic_vad` on `gpt-live-transcribe`).
- **Safe server error diagnostics:** Transcription-mode `"error"` events now surface allowlisted error codes and parameter paths (including `unsupported_parameter`, `invalid_request_error`, `invalid_api_key`, `insufficient_quota`, `rate_limit_exceeded`, `model_not_found`, and `session.audio.input.*` fields) instead of always falling back to a generic connection error — while keeping raw `error.message` strictly redacted.
- **Settings layout polish:** Lifted `OpenAISettingsView` to the top level of **Settings > General** so OpenAI cards sit cleanly without double-nested borders.

## Added

- **OpenAI Studio (`OpenAISettingsView`):** Progressive-disclosure settings panel designed in Google Stitch Canvas with live rate pills (`$0.034/min`, `$0.017/min`, `$0.0045/min`) and session-lock banner.
- **`gpt-transcribe` (`$0.0045/min`):** Committed-turn transcription model with `Semantic VAD` (`eagerness`) or `Server VAD`, multi-language auto-detect, `Topic Prompt`, and sanitized `Keywords / Glossary` chips (`<`, `>`, `\r`, `\n` filtered automatically).
- **OpenAI-exclusive controls & reliability:** Configurable `Streaming Delay` (`minimal`–`xhigh`) for `gpt-live-transcribe`; input-source-aware `Noise Reduction` (`Auto`: Mic Near-field / Mac Audio Off, `Near-field`, `Far-field`, `Off`, plus strength slider); `Include Source Transcript` toggle with flat `$0.034/min` billing notice on `gpt-realtime-translate`; `session.close` → `session.closed` graceful flush; pause/resume flush; 4,000-byte rollover; bounded auto-reconnect (max 2, guarded against graceful stop); non-fatal backpressure drops; `gpt-realtime-whisper` → `gpt-live-transcribe` migration; `gpt-6-luna` `/v1/responses` defaults; and smooth `tanhf` audio soft limiting.

## 한국어 안내

**OpenAI `gpt-live-transcribe` 오류([#33](https://github.com/himomohi/AirTranslate/issues/33))를 수정하고, `gpt-transcribe`·Semantic/Server VAD·스트리밍 지연·입력원별 노이즈 제거·정상 드레인을 갖춘 새 OpenAI Studio 설정 화면을 추가한 `1.30.0` 릴리스입니다.** 라이브 재현과 원인을 공유해 주신 `@manuch1176`님께 감사드립니다.

- **#33 수정**: `gpt-live-transcribe`가 `server_vad`를 거부하던 문제를 `"turn_detection": null`(`delay: "low"` 유지)로 해결했습니다.
- **안전한 오류 진단**: 전사 모드에서도 원문 `error.message`는 가린 채 허용된 오류 코드/파라미터(`unsupported_parameter`, `session.audio.input.turn_detection`, `invalid_api_key` 등)를 표시합니다.
- **OpenAI Studio & 전용 기능**: `gpt-transcribe` (`$0.0045/min`), `Streaming Delay`, `Noise Reduction`(`자동`: 마이크 근거리 / Mac 오디오 끔), 다국어 자동 감지, 주제 프롬프트, 키워드 칩, `session.close` 드레인, 최대 2회 자동 재연결, `gpt-6-luna` `/v1/responses` 기본화, `tanhf` 소프트 리미터, 이중 테두리 없는 설정 레이아웃을 반영했습니다.

## Downloads

Requires macOS 26 or later. This open-source build is ad-hoc signed and has not been notarized by Apple. macOS may ask for approval or permissions again after an update. See the [installation guide](https://github.com/himomohi/AirTranslate/blob/master/docs/GETTING-STARTED.md).

- [Latest stable DMG](https://github.com/himomohi/AirTranslate/releases/latest/download/AirTranslate.dmg)
- [AirTranslate 1.30.0 DMG](https://github.com/himomohi/AirTranslate/releases/download/v1.30.0/AirTranslate-1.30.0.dmg)
- [AirTranslate 1.30.0 ZIP](https://github.com/himomohi/AirTranslate/releases/download/v1.30.0/AirTranslate-1.30.0.zip)
- [Version 1.30.0 release](https://github.com/himomohi/AirTranslate/releases/tag/v1.30.0)
- [AirTranslate repository](https://github.com/himomohi/AirTranslate)

Version **1.30.0 / build 1300**.
