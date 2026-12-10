# AirTranslate 1.25.0

Gemini Live source transcription now uses `gemini-transcribe-live-1` with per-turn Verbatim captions, replacing the previous Gemini 3.5 transcription model while keeping Gemini 4 Live Translate unchanged.

- **Automatic migration.** Saved `gemini-3.5-transcribe-live` selections migrate automatically to `gemini-transcribe-live-1`.
- **Provider boundary.** Live transcription requires your own Gemini API key, and audio sent to the optional Gemini mode is processed by Google. No Gemini batch-file model is included.
- **Internal reliability.** Provider Keychain queries are centralized in `APIKeyStoreCache`, and capture pause/resume state is governed solely by `CaptureControlState`.

## 한국어 요약

- Gemini Live 원문 전사에 `gemini-transcribe-live-1`을 적용하고, 말한 내용을 발화 단위의 Verbatim 자막으로 표시합니다.
- 기존 `gemini-3.5-transcribe-live` 선택은 자동으로 `gemini-transcribe-live-1`로 이어지며, Gemini 4 Live Translate 번역은 그대로 유지됩니다.
- Gemini 모드를 사용하려면 사용자 본인의 Gemini API 키가 필요하며, 해당 모드로 전송된 음성은 Google에서 처리합니다.

## Compatibility and downloads

Requires macOS 26 or later. The DMG and ZIP are ad-hoc signed and unnotarized. If macOS blocks the first launch, follow the [installation guide](https://github.com/himomohi/AirTranslate/blob/master/docs/GETTING-STARTED.md).

- [Latest stable DMG](https://github.com/himomohi/AirTranslate/releases/latest/download/AirTranslate.dmg)
- [AirTranslate 1.25.0 ZIP](https://github.com/himomohi/AirTranslate/releases/download/v1.25.0/AirTranslate-1.25.0.zip)
- [Version 1.25.0 release](https://github.com/himomohi/AirTranslate/releases/tag/v1.25.0)
- [AirTranslate repository](https://github.com/himomohi/AirTranslate)

Version **1.25.0 / build 1250**.
