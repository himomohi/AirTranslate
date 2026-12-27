# AirTranslate 1.32.0

**Adds local KoASR Nano 450M (Korean & Korean–English fine-tune of Cohere Transcribe 2.0 Nano) and resolves five Stitch Loop WCAG 2.2 accessibility insights.** Update directly via **AirTranslate > Check for Updates…** or the bottom-left version badge, or [download the DMG](https://github.com/himomohi/AirTranslate/releases/download/v1.32.0/AirTranslate-1.32.0.dmg).

## Added

- **KoASR Nano 450M local Core ML model (`CohereTranscribeOptions`, `CohereTranscribePipeline`, `CohereCopy`, `CohereSettingsView`):**
  - Pinned `DictionLabs/koasr-nano-450m-coreml` at revision `756ff2f3e3d9c7cc71064356d7f67e5cfb89b0e7` (16-file SHA-256 manifest, `454,607,958` bytes / ~455 MB, Apache 2.0), the Core ML `int8` conversion of `minpeter/koasr-nano-450m` V5.1.3 referenced in `anomalyco/hex#4465` (`ko/en/ja/zh/de/fr` evaluated).
  - Added 3-model **Split Cross-KV** execution (`cohere_encoder_v3.mlmodelc`, `cohere_cross_kv.mlmodelc`, `cohere_decoder_cache_external_v5_int8.mlmodelc`) computing cross-attention keys/values once per 35-second window while preserving `v1.31.1`'s vectorized `computeFlat(audio:)` path.
  - Enabled `Model default` fast previews for KoASR Nano 450M, updated localized model copy and Hugging Face attribution links (`NOTICE`, `docs/cohere-transcribe-2.md`), and added opt-in real inference test `realCoreMLKoASRNanoInference()`.

## Fixed

- **Minimum chip delete target size (`TerminologyChipEditor`, `OpenAISettingsView`):** Enforced `24×24pt` circular hit targets and `8pt` spacing on terminology and OpenAI keyword chip delete buttons (WCAG 2.2 SC 2.5.8), with matching `.airFocusRing` and regression coverage (`terminologyAndOpenAIChipDeleteButtonsMeetMinimumTargetSize()`).
- **Responsive engine table headers & semantics (`docs/index.html`):** Wrapped `#modes-table` in a keyboard-focusable `role="region"` container with `<caption>`, `<th scope="row">`, ARIA table roles, and `@container (width <= 760px)` stacked layout injecting localized column headers via CSS variables.
- **Focus Stage caption languages (`docs/index.html`):** Synchronized `lang` on both `#wb-source-text` (`en`) and `#wb-target-text` (`ko`/`ja`/`zh-Hans`/`en`) across all presets and locales (WCAG 2.2 SC 3.1.2).
- **Korean intro mockup ARIA (`intro.html`):** Set `role="img"` and descriptive `aria-label` on the workspace preview and hid the decorative `.caption-grid` wireframe with `aria-hidden="true"`.
- **Docs demo video text alternative (`docs/index.html`, `docs/assets/airtranslate-readme-demo.vtt`):** Added `aria-labelledby`, a WebVTT visual descriptions `<track>`, and a 4-language expandable `<details>` transcript linked with `aria-details`, and trimmed redundant role wording from `<nav aria-label="Primary">`.

## 한국어 안내

**한국어·한영 코드스위칭에 특화된 로컬 모델 `KoASR Nano 450M`을 추가하고, Stitch Loop 접근성 인사이트 5건을 반영한 `1.32.0` 릴리즈입니다.** 메뉴 막대의 **AirTranslate > 업데이트 확인…** 또는 왼쪽 아래 버전 배지에서 바로 업데이트할 수 있습니다.

- **KoASR Nano 450M (Core ML `int8`, ~455 MB, Apache 2.0)**: `anomalyco/hex#4465`에 소개된 `minpeter/koasr-nano-450m` V5.1.3의 Core ML `int8` 변환본(`DictionLabs/koasr-nano-450m-coreml@756ff2f3`, 16개 파일 SHA-256 고정)을 추가했습니다. 35초 창당 1회 Cross-KV를 사전계산하는 **Split Cross-KV** 3모델 경로(`cohere_encoder_v3` + `cohere_cross_kv` + `cohere_decoder_cache_external_v5_int8`)를 지원합니다.
- **Stitch Loop 접근성 5건 반영**: `TerminologyChipEditor` 및 `OpenAISettingsView` 칩 삭제 버튼 최소 `24×24pt` 타겟 확보, `docs/index.html` 반응형 엔진 비교표(`@container` + 다국어 인라인 열 라벨 + ARIA 시맨틱), Focus Stage 원문·번역 `lang` 동기화, `intro.html` 목업 `role="img"` 및 장식 요소 `aria-hidden="true"`, 데모 비디오 WebVTT 설명 트랙 및 4개 언어 텍스트 대본을 추가했습니다.

## Downloads

Requires macOS 26 or later. This open-source build is ad-hoc signed and has not been notarized by Apple. macOS may ask for approval or permissions again after an update. See the [installation guide](https://github.com/himomohi/AirTranslate/blob/master/docs/GETTING-STARTED.md).

- [Latest stable DMG](https://github.com/himomohi/AirTranslate/releases/latest/download/AirTranslate.dmg)
- [AirTranslate 1.32.0 DMG](https://github.com/himomohi/AirTranslate/releases/download/v1.32.0/AirTranslate-1.32.0.dmg)
- [AirTranslate 1.32.0 ZIP](https://github.com/himomohi/AirTranslate/releases/download/v1.32.0/AirTranslate-1.32.0.zip)
- [Version 1.32.0 release](https://github.com/himomohi/AirTranslate/releases/tag/v1.32.0)
- [AirTranslate repository](https://github.com/himomohi/AirTranslate)

Version **1.32.0 / build 1320**.
