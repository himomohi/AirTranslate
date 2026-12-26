# AirTranslate 1.30.2

**Accessibility and performance update applying all five insights from the latest Stitch Loop daily review.** Update directly via **AirTranslate > Check for Updates…** or the bottom-left version badge, or [download the DMG](https://github.com/himomohi/AirTranslate/releases/download/v1.30.2/AirTranslate-1.30.2.dmg).

![AirTranslate 1.30.2 Before and After](https://github.com/himomohi/AirTranslate/releases/download/v1.30.2/airtranslate-1.30.2-before-after.png)

## Changed

- **OpenAI Studio non-color billing indicators & keyword validation feedback:** Active header rate pills now pair a leading `checkmark.circle.fill` icon, semibold monospaced weight, `1.5pt` accent stroke, and VoiceOver tier label/state/`isSelected` traits so billing tiers never rely on color alone. `OpenAIKeywordSanitizer.merge(raw:existing:)` reports rejected `<`/`>` characters, truncated 64-char entries, skipped duplicates, and 50-keyword cap drops in an inline alert banner with VoiceOver announcements while keeping fully rejected text editable. Also widened `headerCard` to span the full detail column.
- **Pointer-free floating caption repositioning:** Added 5 screen position presets (`Top`, `Center`, `Bottom`, `Bottom left`, `Bottom right`), 4-way `40pt` nudge buttons, and `Reset position` in **Settings > Floating Captions > Placement** and the menu bar with `⌘⌥` + Arrow shortcuts and `⌘⌥0` reset, clamped within `visibleFrame` (`16pt` inset) and persisted across launches.
- **Non-color readiness checklist status:** Replaced color-only 6pt status dots with distinct SF Symbol badges (`checkmark.circle.fill`, `exclamationmark.triangle.fill`, `xmark.circle.fill`), switched missing cloud API key tiles to `key.slash.fill`, rendered compact visible status text inside every readiness tile with VoiceOver state values, and replaced the 5pt warning dot on workflow preset pills with `exclamationmark.triangle.fill`.
- **Provider-switch observer batching & no-op guards:** Added re-entrant `performBatchedSettingsUpdate`, centralized `deactivateOtherProviders(keeping:)`, and `oldValue` equality guards across provider and mode properties so every provider switch runs at most 1 settings persist and 1 model-availability refresh (0 when re-selecting the active provider).
- **Vectorized Cohere mel spectrogram extraction:** Added single-allocation `computeFlat(audio:)` using `vDSP_vsma` pre-emphasis (hardware FMA), hoisted STFT pointer scopes with `vDSP_zvmags` + strided `vDSP_vsmul`, `vDSP_vsadd` + non-aliasing `vvlogf`, vectorized per-row CMVN, and direct `encoderInput(flat:)` copy without intermediate `[[Float]]` allocation. Local Debug benchmarks on Apple Silicon: `12s` window `138.153 ms → 2.319 ms` (`59.57×`), `35s` window `386.873 ms → 5.654 ms` (`68.42×`).

## 한국어 안내

**최신 Stitch Loop 일일 점검에서 제안된 5가지 접근성·성능 개선을 모두 반영한 `1.30.2` 업데이트입니다.** 메뉴 막대의 **AirTranslate > 업데이트 확인…** 또는 왼쪽 아래 버전 배지에서 바로 업데이트할 수 있습니다.

- **OpenAI 설정 비색상 활성 요금 표시 및 키워드 오류 안내**: 상단 요금 배지에 `checkmark.circle.fill` 아이콘, semibold 두께, `1.5pt` 테두리, VoiceOver 선택 상태를 함께 표시하고, `headerCard`를 전체 너비로 맞췄습니다. `<`/`>` 거부, 64자 축약, 중복 건너뜀, 50개 상한 초과를 인라인 배너와 VoiceOver로 알리며 전체 거부 시 입력창을 그대로 유지합니다.
- **드래그 없는 플로팅 자막 위치 이동**: **설정 > 플로팅 자막 > 배치**와 메뉴 막대에 위치 프리셋 5종(`상단`, `가운데`, `하단`, `왼쪽 하단`, `오른쪽 하단`), 4방향 `40pt` 이동 버튼, 위치 초기화를 추가했습니다(`⌘⌥` 방향키, `⌘⌥0` 초기화).
- **준비 상태 체크리스트 비색상 상태 표시**: 6pt 색상 점을 상태별 SF Symbol(`checkmark.circle.fill` / `exclamationmark.triangle.fill` / `xmark.circle.fill`)과 짧은 상태 텍스트로 교체하고, API 키 미입력 타일은 `key.slash.fill`로 구분했습니다.
- **제공자 전환 연쇄 호출 병합 및 중복 가드**: `performBatchedSettingsUpdate`, `deactivateOtherProviders(keeping:)`, `oldValue` 가드로 제공자 전환당 설정 저장·가용성 새로고침을 최대 1회(동일 엔진 재선택 0회)로 제한했습니다.
- **Cohere 멜 스펙트로그램 Accelerate 벡터화**: 단일 버퍼 `computeFlat(audio:)`와 직접 `encoderInput(flat:)` 복사를 적용해 로컬 Debug 벤치마크 기준 `12초` `138.153ms → 2.319ms`(`59.57배`), `35초` `386.873ms → 5.654ms`(`68.42배`) 단축했습니다.

## Downloads

Requires macOS 26 or later. This open-source build is ad-hoc signed and has not been notarized by Apple. macOS may ask for approval or permissions again after an update. See the [installation guide](https://github.com/himomohi/AirTranslate/blob/master/docs/GETTING-STARTED.md).

- [Latest stable DMG](https://github.com/himomohi/AirTranslate/releases/latest/download/AirTranslate.dmg)
- [AirTranslate 1.30.2 DMG](https://github.com/himomohi/AirTranslate/releases/download/v1.30.2/AirTranslate-1.30.2.dmg)
- [AirTranslate 1.30.2 ZIP](https://github.com/himomohi/AirTranslate/releases/download/v1.30.2/AirTranslate-1.30.2.zip)
- [Version 1.30.2 release](https://github.com/himomohi/AirTranslate/releases/tag/v1.30.2)
- [AirTranslate repository](https://github.com/himomohi/AirTranslate)

Version **1.30.2 / build 1302**.
