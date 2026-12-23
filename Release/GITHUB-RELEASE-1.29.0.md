# AirTranslate 1.29.0

**Six verified 2026 transcription and translation models — local Hy-MT3 (1.8B / 7B), Azure MAI-Transcribe-2.5, Qwen Audio 3.1 Realtime Flash, Soniox (`stt-rt-v6`), and Mistral Voxtral Realtime 3.1.** Update directly via **AirTranslate > Check for Updates…** or the bottom-left version badge on 1.27.2–1.28.1, or [download the DMG](https://github.com/himomohi/AirTranslate/releases/download/v1.29.0/AirTranslate-1.29.0.dmg).

![AirTranslate 1.29.0 Before and After](https://github.com/himomohi/AirTranslate/releases/download/v1.29.0/airtranslate-1.29.0-before-after.png)

## Added

- **Local Hy-MT3 1.8B & 7B (on-device `llama.cpp` b12317):** Adds Apache-2.0 **Hy-MT3 1.8B** (`tencent/Hy-MT3-1.8B-GGUF`, Q4_K_M, ~1.35 GB, 102 languages) and **Hy-MT3 7B** (`tencent/Hy-MT3-7B-GGUF`, Q4_K_M, ~5.15 GB, 102 languages, dedicated `<|startoftext|>…<|extra_0|>` template) alongside backward-compatible **Hy-MT2 1.8B**. Includes per-model SHA-256 verification, disk-space checks, and switching in Settings and the mode picker.
- **Azure / Foundry `MAI-Transcribe-2.5`:** Adds the Public Preview 65-language Fast REST model alongside `MAI-Transcribe-2` and `MAI-Transcribe-2-Streaming`.
- **Alibaba Cloud `Qwen Audio 3.1 Realtime Flash`:** Adds `qwen-audio-3.1-realtime-flash` using the Qwen 3.1 Realtime WebSocket protocol with no workspace ID required.
- **Soniox (`stt-rt-v6`, GA):** New provider for realtime transcription and mid-sentence one-way translation across 60+ languages using HTTP `Authorization: Bearer` authentication, redirect rejection, empty-text-frame EOF draining, and independent source/translation ledgers.
- **Mistral Voxtral (`voxtral-mini-transcribe-realtime-3-1`, Public Preview):** New provider for sub-500 ms realtime transcription across 46 languages, paired with Apple or Hy-MT translation.

## Fixed

- Paired Soniox source and translation updates onto the same caption line across streams, ensuring proper finalization and 256-item eviction.
- Restored direct translation mode when switching from a transcribe-only engine (Mistral, Grok, Nari, or Apple Speech Only) to Soniox while preserving relaunch restore behavior.
- Replaced the hardcoded `"Hy-MT2"` missing-model error message with model-specific `HyMTCopy.required(for: model)`.

## Verification Boundaries

- All 915 automated Swift tests, 27 Python packaging tests, permission checks, release build, and secret/path scans pass.
- Live third-party API calls for Soniox, Mistral, Azure `MAI-Transcribe-2.5`, and Qwen Flash require user-supplied provider keys and were not exercised against production billing accounts.
- Local `Hy-MT3 1.8B` / `Hy-MT3 7B` GGUF inference requires explicit user model download and was validated via prompt/manifest/store tests and `llama.cpp` b12317 architecture checks.

## 한국어 안내

**2026년 검증된 신규 전사·번역 모델 6종(로컬 Hy-MT3 1.8B/7B, Azure MAI-Transcribe-2.5, Qwen Audio 3.1 Realtime Flash, Soniox `stt-rt-v6`, Mistral Voxtral Realtime 3.1)**을 추가한 `1.29.0` 릴리스입니다. `1.27.2`~`1.28.1` 사용자는 메뉴 막대의 **AirTranslate > 업데이트 확인…** 또는 왼쪽 아래 버전 배지에서 바로 업데이트할 수 있습니다.

- **로컬 Hy-MT3 1.8B · 7B**: 번들된 `llama.cpp` b12317 런타임에 Apache-2.0 **Hy-MT3 1.8B**(1.35 GB, 102개 언어)와 **Hy-MT3 7B**(5.15 GB, 102개 언어, 전용 `<|startoftext|>…<|extra_0|>` 템플릿)를 추가하고 기존 **Hy-MT2 1.8B** 호환성을 유지했습니다.
- **Azure `MAI-Transcribe-2.5`**: 65개 언어 Fast REST 모델(Public Preview)을 추가했습니다.
- **Qwen Audio 3.1 Realtime Flash**: 워크스페이스 ID 없이 동작하는 실시간 음성/번역 Flash 모델을 추가했습니다.
- **Soniox (`stt-rt-v6`, GA)**: 60개 이상 언어 실시간 전사 및 문장 중 실시간 단방향 번역을 지원하는 신규 제공자를 추가했습니다.
- **Mistral Voxtral (`voxtral-mini-transcribe-realtime-3-1`, Public Preview)**: 500ms 미만 저지연 실시간 전사(46개 언어) 신규 제공자를 추가했습니다.
- **수정**: Soniox 원문·번역 교차 스트림 `itemID` 매칭 및 메모리 정리, 전사 전용 엔진 → Soniox 전환 시 직접 번역 복원, Hy-MT3 미설치 오류 문구를 수정했습니다.

## Downloads

Requires macOS 26 or later. This open-source build is ad-hoc signed and has not been notarized by Apple. macOS may ask for approval or permissions again after an update. See the [installation guide](https://github.com/himomohi/AirTranslate/blob/master/docs/GETTING-STARTED.md).

- [Latest stable DMG](https://github.com/himomohi/AirTranslate/releases/latest/download/AirTranslate.dmg)
- [AirTranslate 1.29.0 DMG](https://github.com/himomohi/AirTranslate/releases/download/v1.29.0/AirTranslate-1.29.0.dmg)
- [AirTranslate 1.29.0 ZIP](https://github.com/himomohi/AirTranslate/releases/download/v1.29.0/AirTranslate-1.29.0.zip)
- [Version 1.29.0 release](https://github.com/himomohi/AirTranslate/releases/tag/v1.29.0)
- [AirTranslate repository](https://github.com/himomohi/AirTranslate)

Version **1.29.0 / build 1290**.
