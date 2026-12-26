# AirTranslate 1.31.0

**Complete accessibility, performance, and security release applying all 20 remaining insights from the Stitch Loop review.** Update directly via **AirTranslate > Check for Updates…** or the bottom-left version badge, or [download the DMG](https://github.com/himomohi/AirTranslate/releases/download/v1.31.0/AirTranslate-1.31.0.dmg).

![AirTranslate 1.31.0 Before and After](https://github.com/himomohi/AirTranslate/releases/download/v1.31.0/airtranslate-1.31.0-before-after.png)

## Changed

### Accessibility (8 Improvements)
- **Light Mode WCAG 2.2 AA Contrast (`AirTranslateDesign.Palette`):** Darkened Light Mode semantic tokens so all 21 foreground/background pairs pass `>= 4.5:1` contrast (Dark Mode unchanged).
- **Hover-Free Floating Caption Controls:** `FloatingCaptionPanel` now supports keyboard focus (`canBecomeKey`), with persistent **Always show overlay controls**, `⌘⌥H` HUD toggle, `⌘⌥K` copy latest caption, `⌘⌥B` cycle backdrop, `.airFocusRing` on HUD buttons, and non-color HUD status icons + VoiceOver labels.
- **Dynamic Type Typography:** Migrated `AirTranslateDesign.Typography` to semantic Dynamic Type font styles and scaled `ScrollableTranscriptText` via `NSFont.preferredFont(forTextStyle: .title2)`.
- **VoiceOver Headers & Labels:** Added `.isHeader` traits on Settings/Library/Menu/Picker/Caption headers, accessible volume `Slider` label and value in `SidebarView`, and distinct Original/Translation Writing Tools labels in `TranscriptLibraryView`.
- **Keyboard Focus Rings:** Added `.airFocusRing` across custom `.buttonStyle(.plain)` and `AirTranslatePressButtonStyle` controls, and kept per-turn copy buttons visible on hover or keyboard focus.
- **Web Docs & Intro Accessibility:** Fixed `scroll-padding-top` (`84px`/`176px`), `scroll-margin-top`, `:focus-visible`, `role="group"`, `aria-live="polite"`, synced `aria-checked`, and dynamic `lang` in `docs/index.html`; updated `--blue: #0062CC`, closing callout contrast, `min-height: 36px` nav links, and accessible mobile navigation in `intro.html`.

### Performance (10 Improvements)
- **Async Startup Keychain Checks:** Initialized all 11 `has*APIKey` flags to `false` and resolved Keychain presence off `@MainActor` with mutation guards.
- **Dubbing Speech Progress Caching:** Cached static regex/`CharacterSet` instances, stored per-unit `bigrams`, and switched eviction to $O(1)$ reference-counted queue compaction.
- **Floating Caption Layout Cache:** Increased default LRU cap from `2` to `16`, cached `NSFont` attributes dictionaries, and added lightweight `hasAnyVisibleCaptionText(in:)`.
- **Cohere Buffer Short-Circuit:** Checked `active && !paused && !failed` before converting `CMSampleBuffer` audio to `Float32`.
- **Lock-Reduced Audio Pipelines:** Released locks before PCM conversion, Base64 encoding, and WebSocket enqueue across `AudioSamplePipelineRegistry`, `GeminiLiveTranslationService`, `SonioxRealtimeTranslationService`, and `MistralRealtimeTranscriber`.
- **Model Store Manifest Cache & Concurrency:** Persisted `.airtranslate-verified-manifest.json` fingerprints, removed duplicate staging verification in `EmbeddingGemmaModelStore`, and bounded downloads to 3 concurrent transfers.
- **Bounded Multi-Segment Translation:** Translated concurrent-safe multi-segment paragraphs up to 4-way concurrently while preserving exact output order (Hy-MT and streaming OpenAI remain serial).
- **Linear-Time Prefix Scan:** Rewrote `TranscriptTextProcessor.originalIndex` to $O(N)$ / $O(1)$ space.
- **Single-Key & Coalesced Settings Persistence:** Avoided full ~75-key rewrites on slider/color drags and added 150 ms coalesced persistence for OpenAI noise-reduction strength with flush on discrete saves and quit.
- **Signature-Skipped Autosave & Async Library Refresh:** Skipped unchanged 30 s autosave checkpoints, dispatched dirty autosaves onto a background serial queue (drained on final save/library access), cached preview metadata, and added `refreshSavedTranscriptsAsync()`.

### Security (2 Improvements)
- **Gemini Live Header Authentication:** Switched WebSocket connections to `x-goog-api-key` HTTP header authentication via `liveWebSocketRequest(apiKey:)` instead of `?key=` URL query parameters.
- **Qwen Result URL SSRF Protection & Streaming Byte Cap:** Added `validatedResultURL(_:)` allowlisting `.aliyuncs.com`, `.qwencloudapi.com`, and `.qwencloud.com` HTTPS hosts and switched fetches to `session.bytes(for:)` bounded by `maximumTranscriptBytes`.

### Permissions & Signing Continuity
- **Drag-and-Drop Screen Recording Permission Guide:** Added an interactive 3-column onboarding stage in **Settings > Permissions** with a native Finder-identical `NSDraggingSource` `AirTranslate.app` tile, miniature System Settings drop-target preview card (click to open `Privacy_ScreenCapture`), Reduce Motion support, and keyboard-first actions (**Open System Settings**, **Show in Finder**, **Relaunch**).
- **Persistent Code Signing Helpers & Status Badge:** Added `script/signing_identity.sh` (`--local` preserves macOS TCC permissions using your local certificate; `--release` auto-selects `Developer ID Application` when available and otherwise ad-hoc), `script/install_local_app.sh` for safe certificate-signed local installs, and the in-app `AppSigningStatus` badge showing whether updates preserve permissions.

## 한국어 안내

**Stitch Loop 점검에서 남은 20가지 접근성·성능·보안 개선을 모두 반영한 `1.31.0` 업데이트입니다.** 메뉴 막대의 **AirTranslate > 업데이트 확인…** 또는 왼쪽 아래 버전 배지에서 바로 업데이트할 수 있습니다.

- **접근성 (8건)**: 라이트 모드 WCAG 2.2 AA(`>= 4.5:1`) 대비 개선, 마우스 호버 없이 쓰는 플로팅 자막 컨트롤(`⌘⌥H` HUD 토글, `⌘⌥K` 최근 자막 복사, `⌘⌥B` 배경 전환, 컨트롤 항상 표시 옵션, 키보드 포커스 지원), Dynamic Type 글꼴 전환, VoiceOver 헤딩/슬라이더/쓰기 도구 라벨 보강, 커스텀 버튼 포커스 링(`.airFocusRing`), `docs/index.html` 및 `intro.html` 웹 접근성 개선.
- **성능 (10건)**: 시작 시 키체인 11건 비동기 확인, `DubbingSpeechProgress` 바이그램 캐시 및 O(1) 만료, 플로팅 자막 레이아웃 캐시 16개 확장, 비활성 Cohere 버퍼 변환 스킵, 오디오 콜백 락 구간 축소, 모델 저장소 매니페스트 캐시·3병렬 다운로드, 다중 문장 4병렬 번역, `TranscriptTextProcessor.originalIndex` O(N) 최적화, 슬라이더 단일 키/150ms 병합 저장, 변경 없는 자동 저장 스킵 및 비동기 기록함 새로고침.
- **보안 (2건)**: Gemini Live WebSocket `x-goog-api-key` 헤더 인증 전환(URL 쿼리 키 제거), Qwen 결과 URL SSRF 허용 목록 검증 및 스트리밍 바이트 상한 적용.

## Downloads

Requires macOS 26 or later. This open-source build is ad-hoc signed and has not been notarized by Apple. macOS may ask for approval or permissions again after an update. See the [installation guide](https://github.com/himomohi/AirTranslate/blob/master/docs/GETTING-STARTED.md).

- [Latest stable DMG](https://github.com/himomohi/AirTranslate/releases/latest/download/AirTranslate.dmg)
- [AirTranslate 1.31.0 DMG](https://github.com/himomohi/AirTranslate/releases/download/v1.31.0/AirTranslate-1.31.0.dmg)
- [AirTranslate 1.31.0 ZIP](https://github.com/himomohi/AirTranslate/releases/download/v1.31.0/AirTranslate-1.31.0.zip)
- [Version 1.31.0 release](https://github.com/himomohi/AirTranslate/releases/tag/v1.31.0)
- [AirTranslate repository](https://github.com/himomohi/AirTranslate)

Version **1.31.0 / build 1310**.
