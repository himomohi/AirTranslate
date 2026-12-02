# AirTranslate 1.22.0

AirTranslate 1.22.0 upgrades Gemini Live speech translation to **Gemini 4 Live Translate** (`gemini-4-live-translate`), adds Vietnamese language support, and improves Apple Mode short-utterance ordering, long-caption performance, and Saved Transcripts reliability.

## Gemini 4 Live Translate

- **Model upgrade**: Real-time Gemini translation now uses `gemini-4-live-translate` for faster startup and speech-to-speech translation across 70+ languages. Saved `gemini-3.5-live-translate-preview` preferences migrate automatically.
- **Voice options**: Instant speaker voice replication remains the default (`speechConfig` omitted), or you can select a prebuilt preset voice (`Kore`, `Puck`, `Charon`, `Fenrir`, `Aoede`, `Leda`, `Orus`, `Zephyr`) in **Settings > General**.

## Community Contributions

- **Vietnamese language support**: Added Vietnamese (`vi-VN`) as a source and target language ([#22](https://github.com/himomohi/AirTranslate/pull/22) by [@kwanLeeFrmVi](https://github.com/kwanLeeFrmVi)).
- **Saved Transcripts layout**: Wrapped Saved Transcripts header actions onto a second row on narrower windows ([#23](https://github.com/himomohi/AirTranslate/pull/23) by [@kwanLeeFrmVi](https://github.com/kwanLeeFrmVi)).

## Captions & Saved Transcripts

- **Apple Mode short utterances**: Preserves the first translation of consecutive short utterances and keeps late caption corrections in their original row and queue position.
- **Long captions & VoiceOver**: Renders the visible tail of long transcripts without scanning the full text, reduces work when comparing speech revisions, and exposes original and translated text per caption card for VoiceOver.
- **Saved transcripts**: Loads the library list on open, keeps search/edit/export scoped to filtered results, detects external file edits before saving, attempts to restore original bytes if translation saving fails, keeps open drafts when cleanup runs or a record is unreadable, skips folders/symlinks on deletion, and isolates screenshot demo records.

## 한국어 요약

- **Gemini 4 Live Translate 적용**: 실시간 음성 번역 모델을 `gemini-4-live-translate`로 업그레이드하고 기존 `gemini-3.5-live-translate-preview` 설정을 자동 이전했습니다. 기본값은 실시간 화자 음성 복제이며, **설정 > 일반**에서 프리셋 음성을 선택할 수 있습니다.
- **커뮤니티 기여 PR 반영**: 베트남어(`vi-VN`) 원문/번역 언어 추가([#22](https://github.com/himomohi/AirTranslate/pull/22), [@kwanLeeFrmVi](https://github.com/kwanLeeFrmVi)) 및 좁은 창에서 저장된 기록 헤더 버튼 줄바꿈 개선([#23](https://github.com/himomohi/AirTranslate/pull/23), [@kwanLeeFrmVi](https://github.com/kwanLeeFrmVi)).
- **자막·보관함 개선**: Apple 기본 모드에서 연속된 짧은 발화의 첫 번역을 보존하고 늦은 교정도 원래 자막 줄과 대기 순서를 유지합니다. 긴 자막 표시·비교 성능, VoiceOver 자막 카드 읽기, 보관함 외부 수정 충돌 감지·복원 및 임시 데모 격리를 강화했습니다.

## Compatibility and downloads

Requires macOS 26 or later (optional EmbeddingGemma 2 file transcription requires Apple Silicon and macOS 27 or later). The open-source DMG and ZIP are ad-hoc signed and unnotarized. If macOS blocks the first launch, follow the [installation guide](https://github.com/himomohi/AirTranslate/blob/master/docs/GETTING-STARTED.md).

- [Latest stable DMG](https://github.com/himomohi/AirTranslate/releases/latest/download/AirTranslate.dmg)
- [AirTranslate 1.22.0 ZIP](https://github.com/himomohi/AirTranslate/releases/download/v1.22.0/AirTranslate-1.22.0.zip)
- [Version 1.22.0 release](https://github.com/himomohi/AirTranslate/releases/tag/v1.22.0)
- [AirTranslate repository](https://github.com/himomohi/AirTranslate)

Version **1.22.0 / build 1220**.
