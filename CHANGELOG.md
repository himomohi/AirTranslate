# Changelog

All notable changes to AirTranslate are documented in this file.

Former README release highlights: [English](Release/README-HISTORY/README.md), [한국어](Release/README-HISTORY/README.ko.md), [日本語](Release/README-HISTORY/README.ja.md), [简体中文](Release/README-HISTORY/README.zh-CN.md).

## 1.33.1 - 2026-12-31

### Changed

- **Commercial GA Microsoft MAI lineup (`MicrosoftAudioModel`, `AzureMAITranscriber`, `TranslationSessionStore`, `APIKeySettingsView`, `SettingsView`, `ProcessingModePicker`, `ProcessingModeInfo`, `ModelLicenseCatalog`):**
  - Removed the two Microsoft MAI Public Preview transcription models (`MAI-Transcribe-2.5` and `MAI-Transcribe-2-Streaming`, including `AzureMAIStreamingTranscriber` and Foundry streaming endpoint/deployment settings).
  - Retained only commercial GA **`MAI-Transcribe-2`** (Azure Speech REST, 5-second segments) alongside **`MAI-Voice-2.1`** and **`MAI-Voice-2.1-Flash`** (OpenRouter).
  - Automatically migrates legacy saved `"MAI-Transcribe-2.5"` or `"MAI-Transcribe-2-Streaming"` selections back to `MAI-Transcribe-2` on startup.
  - Simplified Azure MAI titles and picker UI (dropped `(Preview)` suffix and Foundry deployment inputs).

### Documentation

- Bundled the updated **Apache-2.0 (§§7–8) vs. BYOK user responsibility & disclaimer boundary** into `THIRD_PARTY_NOTICES.md`, `docs/microsoft-mai-audio.md`, and all four localized READMEs.
- Synced `docs/processing-mode-pricing.md`, `docs/GETTING-STARTED.md`, `Release/PRIVACY-NOTICE.md`, and all four localized READMEs (`README.md`, `README.ko.md`, `README.ja.md`, `README.zh-CN.md`) to **v1.33.1**.

## 1.33.0 - 2026-12-31

### Added

- **Qwen-Audio-4 model series (`QwenTranslationModel`, `QwenRealtimeTranslationService`, `QwenAudioFileTranscriptionService`, `QwenSpeechOutput`, `IntelligenceModel`):**
  - Added **`qwen-audio-4-live`** (full-duplex WebSocket `/api-ws/v1/live` with `session.model = "beta"`, `delegation.type = "none"`, `start_ms`-scoped segment handling, and `session.close` shutdown).
  - Added **`qwen-audio-4-asr-streaming`** (153-language duplex streaming STT via `/api-ws/v1/inference` with binary PCM16 frames, heartbeat filtering, Apple Translation pairing, and Transcribe Only mode).
  - Added **`qwen-audio-4-asr`** synchronous HTTP file transcription (public HTTPS audio URL, up to 5 minutes, 153 languages) alongside async `qwen-audio-3.1-asr-flash-filetrans` with a model picker in Settings > General.
  - Added **`qwen-audio-4-tts`** translated speech synthesis (138 languages, SSE streaming 24 kHz mono PCM16-to-WAV, 6 curated v4 voices, redirect-rejecting HTTP client, and device routing).
  - All Qwen-Audio-4 models use the existing Singapore QwenCloud API key (`AirTranslate.Qwen`) without requiring a workspace ID.
- **Model & provider license transparency (`ModelLicenseCatalog`, `ModelLicensesSheetView`, `SettingsView`, `THIRD_PARTY_NOTICES.md`, `install_notices.sh`, `verify_release_set.py`):**
  - Added a dedicated **Licenses & Model Terms** section and full modal sheet in **Settings > Info** covering included open-source code, optional on-device downloads, Apple frameworks, and all 10 BYOK cloud API providers.
  - Bundled `THIRD_PARTY_NOTICES.md` inside `Contents/Resources/` and added allowlist verification in `script/verify_release_set.py`.
  - Added inline **Microsoft MAI** commercial API vs. personal-only MAI Labs playground / Public Preview no-SLA notices in Azure MAI and MAI Voice settings, plus an inline **Google Gemma Prohibited Use Policy** notice and link in `EmbeddingGemmaTranscriptionView`.

### Fixed

- **Qwen Audio 4 ASR Streaming mode transitions (`TranslationSessionStore`):**
  - Require Apple Translation language assets when starting `qwen-audio-4-asr-streaming` in Translation mode while requiring no local translation assets in Transcribe Only mode.
  - Preserve `qwen-audio-4-asr-streaming` when toggling Transcribe Only (while still turning off realtime translation models) and pick a fallback target language when switching from a same-language pair.

### Documentation

- Expanded `THIRD_PARTY_NOTICES.md`, `docs/microsoft-mai-audio.md`, `docs/qwen-livetranslate.md`, `docs/processing-mode-pricing.md`, and `Release/PRIVACY-NOTICE.md` with the complete BYOK cloud license matrix and official Qwen-Audio-4 endpoints and 2026-12-31 Singapore pricing.
- Upgraded all four localized READMEs (`README.md`, `README.ko.md`, `README.ja.md`, `README.zh-CN.md`) with a scannable 3-tier **License & Model Terms** overview table and Qwen-Audio-4 / MAI clarifications.

## 1.32.3 - 2026-12-30

### Fixed

- **Update checks under VPN/proxy connections ([#39](https://github.com/himomohi/AirTranslate/issues/39)):**
  - Send `User-Agent: AirTranslate/<version>` and `X-GitHub-Api-Version: 2022-11-28` on the primary GitHub REST API check (`api.github.com/repos/himomohi/AirTranslate/releases/latest`).
  - Fall back to the verified `https://github.com/himomohi/AirTranslate/releases/latest` redirect `Location` header when the API request fails (for example HTTP 403/429 rate limits on shared VPN exit IPs or transient network errors), while keeping `CancellationError` and invalid versions non-fallback.
  - Validate the redirect URL strictly (HTTPS, `github.com`, no userinfo/port/query/fragment, exact repository tag path prefix, strict `vX.Y.Z` semver) and leave `diskImage` unset on the fallback path so unverified installers are never downloaded automatically.

## 1.32.2 - 2026-12-29

### Installation

- The DMG pairs the app and Applications folder with a blue waveform arrow. The background includes standard and Retina resolutions. The app and updater code are unchanged from 1.32.1.

## 1.32.1 - 2026-12-29

### Documentation

- Link the [model and open source credits](THIRD_PARTY_NOTICES.md) from every README and the documentation footer. Record the Hy-MT3 sources and include their license with local and release builds.

### Fixed

- Keep the Hy-MT preview, Azure MAI streaming deployment and Qwen audio URL labels visible after typing. Use the same localized names for VoiceOver.
- Keep keyboard focus visible on small documentation pages, add skip links, fix the introduction's heading order and improve selection contrast in all three radio groups. Narrow screens now show the full width of stacked comparison cells.

### Performance

- Reuse process tap input and output PCM buffers across callbacks and assemble 20 ms packets in fixed storage. Core Media owns each delivered packet so consumers can retain it while the next packet is filled.

## 1.32.0 - 2026-12-27

### Added

- **KoASR Nano 450M local Korean/English ASR (`CohereTranscribeOptions`, `CohereTranscribePipeline`, `CohereCopy`, `CohereSettingsView`):**
  - Added `CohereTranscribeModel.koasrNano` (`DictionLabs/koasr-nano-450m-coreml`, revision `756ff2f3e3d9c7cc71064356d7f67e5cfb89b0e7`, 16-file SHA-256 pinned manifest, `454,607,958` bytes / ~455 MB, Apache 2.0) — the Core ML `int8` conversion of `minpeter/koasr-nano-450m` V5.1.3 featured in `anomalyco/hex#4465`, tuned for Korean and Korean–English code-switching (`ko/en/ja/zh/de/fr` evaluated).
  - Extended `CohereTranscribePipeline` to support the 3-model **Split Cross-KV** Core ML layout (`cohere_encoder_v3.mlmodelc`, `cohere_cross_kv.mlmodelc`, `cohere_decoder_cache_external_v5_int8.mlmodelc`), computing cross-attention keys/values once per 35 s window while preserving the existing `v1.31.1` `computeFlat(audio:)` / `encoderInput(flat:)` path.
  - Enabled `CohereCaptionPacing.modelDefault` previews for `koasrNano`, updated localized summaries/model guidance across all four languages, linked each model to its upstream Hugging Face card, and updated `NOTICE` and `docs/cohere-transcribe-2.md`.
  - Added manifest/layout tests in `CohereTranscribeModelStoreTests`, pacing tests in `CohereSessionTests`, and opt-in real inference test `realCoreMLKoASRNanoInference()` in `CohereTranscribePipelineTests`.

### Fixed

- **Stitch Loop accessibility improvements (5 insights, WCAG 2.2):**
  - **Minimum chip delete target size (`TerminologyChipEditor`, `OpenAISettingsView`):** Enforced a `24×24pt` circular hit area and `8pt` chip spacing on both terminology and OpenAI keyword delete buttons, raised the xmark size to `10pt` bold with `.airFocusRing`, and added `terminologyAndOpenAIChipDeleteButtonsMeetMinimumTargetSize()`.
  - **Responsive engine comparison table (`docs/index.html`):** Wrapped `#modes-table` in a keyboard-scrollable `role="region"` container (`container-type: inline-size`) with a `<caption>`, `<th scope="row">`, ARIA table roles, and `@container (width <= 760px)` stacked layout injecting localized column headers via CSS variables (`--col-path`, `--col-behavior`, `--col-cost`).
  - **Focus Stage caption language attributes (`docs/index.html`):** Added static and dynamic `lang` synchronization for both `#wb-source-text` (`lang="en"`) and `#wb-target-text` (`ko`/`ja`/`zh-Hans`/`en`) across all presets and UI locales (WCAG 2.2 SC 3.1.2).
  - **Korean intro workspace mockup ARIA (`intro.html`):** Added `role="img"` with descriptive `aria-label` on `.panel.live-window` and marked the decorative `.caption-grid` wireframe with `aria-hidden="true"`.
  - **Demo video text alternative (`docs/index.html`, `docs/assets/airtranslate-readme-demo.vtt`):** Added `aria-labelledby`, a WebVTT visual description `<track>`, and a 4-language expandable `<details>` transcript linked via `aria-details`, and removed the redundant "navigation" word from `<nav aria-label="Primary">`.

## 1.31.1 - 2026-12-26

### Fixed

- **Continuous CPU/layout storm in Settings > Permissions (`ScreenRecordingDragDropGuideView`, `AppSigningStatus`, `SettingsView`):**
  - Removed the continuous `TimelineView(.animation(minimumInterval: 0.08))` loop from the dashed flow connector (replaced with a static dashed arrow that highlights during active drags) and removed both `ViewThatFits(in: .horizontal)` wrappers in favor of direct `HStack` layouts, eliminating repeated `NSHostingView.layout()` / `SizeFittingLayoutComputer` passes.
  - Added `@MainActor` `iconCache` for `NSWorkspace.shared.icon(forFile:)`, guarded `AppBundleDragSourceView.updateNSView` so unchanged bundle URLs do not reassign drag metadata, and guarded `NativeBundleDragView.updateTrackingAreas()` by `lastTrackingBounds`.
  - Cached `AppSigningStatus.current()` once per process via `private static let cachedCurrent` so Security code-signing inspection no longer runs on every render, and guarded `SettingsView.refreshPermissionStatuses()` to assign `@State` only when permission values change.
  - Added `AppSigningStatusTests.currentStatusIsCachedAndDeterministic()`.
  - Measured live on macOS with the Screen Recording guide expanded: `ps` CPU dropped from `22.1%` to `0.0%`, `top` CPU from `13.6%` to `0.1%`, threads from `9` to `4`, and `sample` layout-storm frames to `0`.

## 1.31.0 - 2026-12-26

### Changed

- **Full Accessibility & Contrast System (`AirTranslateDesign`, `FloatingCaptionWindowController`, `FloatingCaptionWindowView`, `CaptionMenuControls`, `CaptionBoardView`, `SidebarView`, `MenuBarStatusView`, `TranscriptLibraryView`, `docs/index.html`, `intro.html`):**
  - Updated Light Mode semantic tokens in `AirTranslateDesign.Palette` so all 21 foreground/background pairs meet WCAG 2.2 AA (`>= 4.5:1`), leaving Dark Mode untouched; exposed `lightHex`/`darkHex` for automated contrast verification.
  - Enabled keyboard-first floating caption controls: `FloatingCaptionPanel` accepts key focus (`canBecomeKey`), added persistent **Always show overlay controls**, `⌘⌥H` HUD toggle, `⌘⌥K` copy latest caption, `⌘⌥B` cycle backdrop, `.airFocusRing` on HUD actions, and non-color HUD status icons + VoiceOver labels.
  - Migrated `AirTranslateDesign.Typography` to Dynamic Type font styles and scaled `CaptionBoardView.ScrollableTranscriptText` via `NSFont.preferredFont(forTextStyle: .title2)`.
  - Added `.accessibilityAddTraits(.isHeader)` on section/page headers, labeled `SidebarView` volume `Slider` with accessible value, gave `TranscriptLibraryView` Writing Tools buttons distinct Original/Translation labels, applied `.airFocusRing` across custom `.buttonStyle(.plain)` / `AirTranslatePressButtonStyle` controls, and kept per-turn copy buttons visible on hover or keyboard focus.
  - Hardened `docs/index.html` (`scroll-padding-top` `84px`/`176px`, `scroll-margin-top`, `[tabindex="0"]:focus-visible`, `role="group"` on `.checklist`, `aria-live="polite"`, synced `aria-checked`, dynamic `lang` on translated caption) and `intro.html` (`--blue: #0062CC`, higher-contrast closing banner, `min-height: 36px` nav links, accessible mobile nav).

### Performance

- **Async startup Keychain checks (`TranslationSessionStore`):** Initialized all 11 `has*APIKey` flags to `false` and checked Keychain presence asynchronously off `@MainActor` with mutation guards so user or test updates are never overwritten.
- **Dubbing speech progress caching (`DubbingSpeechProgress`):** Cached static whitespace regex and `CharacterSet` instances, stored per-unit `bigrams` sets, and switched eviction to $O(1)$ reference-counted head-index queue compaction.
- **Floating caption layout cache (`FloatingCaptionLayoutCache`, `FloatingCaptionWindowView`):** Raised default LRU capacity `2 → 16`, cached `NSFont` descriptor attributes dictionaries, and added lightweight `hasAnyVisibleCaptionText(in:)` for `FloatingWindowConfiguratorBridge`.
- **Cohere inactive buffer skip (`CohereLiveTranscriber`):** Guarded `active && !paused && !failed` before converting `CMSampleBuffer` samples to `Float32`.
- **Lock-reduced audio pipeline & streaming (`AudioSamplePipelineRegistry`, `GeminiLiveTranslationService`, `SonioxRealtimeTranslationService`, `MistralRealtimeTranscriber`):** Released locks before PCM conversion, Base64 encoding, and WebSocket enqueue while preserving safe teardown draining via `NSCondition`.
- **Model store manifest cache & bounded downloads (`EmbeddingGemmaModelStore`, `CohereTranscribeModelStore`):** Added persistent `.airtranslate-verified-manifest.json` fingerprint caching, removed duplicate staging verification in `EmbeddingGemmaModelStore`, and parallelized downloads with `maxConcurrentDownloads = 3`.
- **Bounded concurrent multi-segment translation (`TranslationSessionStore`):** Parallelized concurrent-safe multi-segment paragraphs (`maxConcurrentSegments = 4`) preserving exact order and contiguous progress updates while keeping Hy-MT and streaming OpenAI serial.
- **Linear-time prefix scan (`TranscriptTextProcessor`):** Rewrote `originalIndex(in:afterNormalizedPrefix:)` to strict $O(N)$ / $O(1)$-space cursor traversal.
- **Coalesced & single-key settings writes (`TranslationSessionStore`, `AirTranslateApp`):** Switched continuous sliders/color fields to `persistSingleSetting(_:)` and added 150 ms debounced `persistSelectedSettingsCoalesced()` for OpenAI noise-reduction strength with flush on discrete saves and quit.
- **Off-MainActor transcript library & signature-skipped autosave (`TranslationSessionStore`, `TranscriptLibraryView`):** Skipped unchanged 30 s autosave checkpoints, moved dirty autosave writes to a background serial queue (drained on final save/library access), added preview metadata caching, and introduced `refreshSavedTranscriptsAsync()`.

### Security

- **Gemini Live header auth (`GeminiLiveTranslationService`):** Switched WebSocket startup to `liveWebSocketRequest(apiKey:)` using the `x-goog-api-key` HTTP header instead of `?key=` query parameters.
- **Qwen result URL SSRF protection & streaming size cap (`QwenAudioFileTranscriptionService`):** Added `validatedResultURL(_:)` allowlisting `.aliyuncs.com`, `.qwencloudapi.com`, and `.qwencloud.com` HTTPS endpoints (blocking IP literals, `localhost`, non-443 ports, and userinfo) and switched fetches to `session.bytes(for:)` bounded by `maximumTranscriptBytes`.

### Added

- **Drag-and-drop Screen Recording permission guide (`ScreenRecordingDragDropGuideView`, `PermissionSetupCopy`, `SettingsView`):** Added a 3-column interactive onboarding stage inside **Settings > Permissions** featuring a Finder-identical native `NSDraggingSource` (`public.file-url`) `AirTranslate.app` tile, animated directional flow (respects Reduce Motion), miniature macOS System Settings drop-target preview card (click-to-open `Privacy_ScreenCapture`), and a keyboard-first 3-step action bar (**Open System Settings**, **Show in Finder**, **Relaunch**), localized in all four languages.
- **Persistent code signing continuity & runtime status (`script/signing_identity.sh`, `script/install_local_app.sh`, `AppSigningStatus`, `Release/build_open_source_release.sh`):** Added shared signing identity resolution (`--local` auto-selects `Developer ID Application` → `Apple Development` → `AirTranslate Local Signing` → ad-hoc so local updates keep macOS TCC permissions; `--release` only auto-selects `Developer ID Application` or ad-hoc without leaking personal dev certs). Added `AppSigningStatus` (`Security.framework`) to display whether the running app preserves permissions across updates and warn when running from `/Volumes/`, plus clearer signing-change wording in `AppUpdateCopy.signingIdentityChanged`.

## 1.30.2 - 2026-12-26

### Changed

- **OpenAI Studio non-color billing indicators & keyword feedback (`OpenAISettingsView`, `OpenAIRealtimeOptions`):** Header rate pills now combine a leading `checkmark.circle.fill` glyph, semibold monospaced weight, thicker `1.5pt` accent stroke, and VoiceOver tier label/state/`isSelected` traits so active pricing is never conveyed by color alone. `OpenAIKeywordSanitizer.merge(raw:existing:)` reports rejected `<`/`>` entries, truncated 64-character terms, skipped duplicates, and 50-keyword cap drops in an inline alert banner with VoiceOver announcements while keeping fully rejected input editable. Expanded `headerCard` to full detail-column width.
- **Pointer-free floating caption repositioning (`FloatingCaptionWindowController`, `FloatingCaptionSettingsView`, `CaptionMenuControls`):** Added 5 screen position presets (`Top`, `Center`, `Bottom`, `Bottom left`, `Bottom right`), 4-way `40pt` nudge controls, and `Reset position` in **Settings > Floating Captions > Placement** and the menu bar with `⌘⌥` + Arrow shortcuts and `⌘⌥0` reset, clamped within `visibleFrame` (`16pt` inset) and persisted across launches.
- **Readiness checklist non-color status (`WorkspaceReadinessSurface`, `WorkspaceReadinessCard`):** Replaced color-only 6pt status dots with distinct SF Symbol badges (`checkmark.circle.fill`, `exclamationmark.triangle.fill`, `xmark.circle.fill`), switched missing-key engine tiles to `key.slash.fill`, rendered compact visible status text inside every readiness tile with VoiceOver state values, and replaced the 5pt warning dot on `WorkflowPresetTile` with `exclamationmark.triangle.fill`.
- **Provider-switch batching & no-op guards (`TranslationSessionStore`):** Added re-entrant `performBatchedSettingsUpdate`, centralized `deactivateOtherProviders(keeping:)`, and `oldValue` equality guards across provider and mode properties so each provider switch triggers at most 1 settings persist and 1 model-availability refresh (0 when re-selecting the active provider).
- **Vectorized Cohere mel spectrogram extraction (`CohereMelSpectrogram`):** Added single-allocation `computeFlat(audio:)` using `vDSP_vsma` pre-emphasis (hardware FMA), hoisted STFT pointer scopes with `vDSP_zvmags` + strided `vDSP_vsmul`, `vDSP_vsadd` + non-aliasing `vvlogf`, vectorized per-row CMVN (`vDSP_meanv`, `vDSP_vsadd`, `vDSP_svesq`, `vDSP_vsdiv`, `vDSP_vclr`), and direct `encoderInput(flat:)` copy without intermediate `[[Float]]` allocation. Local Debug benchmarks on Apple Silicon: `12s` window `138.153 ms → 2.319 ms` (`59.57×`), `35s` window `386.873 ms → 5.654 ms` (`68.42×`).

## 1.30.1 - 2026-12-26

### Changed

- **Translated speech output routing:** Reused the resolved Core Audio output device ID in `SpeechDevicePlayer.preparePlaybackRoute(uid:)` while the selected speaker UID stays unchanged, re-resolving on device-list changes, audio engine configuration changes, `stop()`, or playback errors. `SpeechOutputDeviceCatalog.deviceID(forUID:)` now resolves UIDs directly via `kAudioHardwarePropertyTranslateUIDToDevice` with output-channel validation and falls back to full device enumeration if the property lookup fails.
- **Mistral Voxtral realtime partial captions:** Updated `MistralTranscriptLedger` to track whitespace boundaries incrementally per delta (preserving the 1 MiB raw byte cap including trimmed whitespace), decoupled partial hypothesis delivery from the WebSocket receive loop with immediate first-partial delivery and 50 ms coalescing for subsequent partials, awaited any in-flight partial before delivering `transcription.done`, and skipped redundant non-final UI redraws when normalized text and detected language are unchanged.
- **Benchmarks & docs:** Added deterministic routing/coalescing regression tests, opt-in `SpeechStreamingBenchmarks` (`AIRTRANSLATE_STREAM_BENCH=1`), and performance notes in `docs/speech-streaming-performance.md`, `docs/mistral-voxtral-stt.md`, and `structure/README.md`.

## 1.30.0 - 2026-12-24

### Added

- New **OpenAI Studio** settings panel (`OpenAISettingsView`) designed in Google Stitch Canvas with `AirTranslateDesign` tokens, rate pills (`$0.034/min`, `$0.017/min`, `$0.0045/min`), session-lock banner, and progressive disclosure per active mode.
- **`gpt-transcribe`** (`$0.0045/min`) committed-turn realtime transcription model with selectable **`Semantic VAD`** (`eagerness`) or **`Server VAD`**, multi-language auto-detect, `Topic Prompt`, and sanitized `Keywords / Glossary` chips.
- Configurable OpenAI-exclusive controls: `Streaming Delay` (`minimal`–`xhigh`) for `gpt-live-transcribe`, input-source-aware `Noise Reduction` (`Auto`: Mic Near-field / Mac Audio Off, `Near-field`, `Far-field`, `Off`, plus strength slider), `Include Source Transcript` toggle with flat `$0.034/min` billing notice for `gpt-realtime-translate`, and 4,000-byte paragraph rollover.
- Graceful `session.close` → `session.closed` draining on `gpt-realtime-translate`, `input_audio_buffer.commit` draining on transcription sessions, pause/resume throttle flushing, bounded auto-reconnect (max 2, guarded against graceful stop), non-fatal audio backpressure drops, and `gpt-realtime-whisper` → `gpt-live-transcribe` migration on restore.
- Updated `OpenAITranslationService` (`/v1/responses`) defaults to **`gpt-6-luna`** (`reasoning.effort: "none"`), removed non-retryable 4xx double-sends, added HTTP-date `Retry-After` parsing, multi-part text joining, and error redaction.
- Added smooth `tanhf` soft limiting (`0.85`) and optional `onFailure` route-failure callback on `OpenAIRealtimeAudioOutput` (keeping Gemini and Qwen callers compatible).

### Fixed

- **Issue [#33](https://github.com/himomohi/AirTranslate/issues/33):** `gpt-live-transcribe` now encodes `"turn_detection": null` (preserving `delay: "low"`), fixing OpenAI's rejection of `server_vad` on `gpt-live-transcribe`.
- Transcription-mode `"error"` events now preserve allowlisted `safeDiagnostic` fields (`unsupported_parameter`, `invalid_request_error`, `invalid_api_key`, `insufficient_quota`, `rate_limit_exceeded`, `model_not_found`, and safe `session.audio.input.*` parameter paths) instead of collapsing every error to a generic connection failure, while keeping raw `error.message` strictly redacted.
- Moved `OpenAISettingsView` to the top level of `Settings > General` so OpenAI cards no longer render double-nested inside the Mode Settings card.

## 1.29.0 - 2026-12-24

### Added

- Local **Hy-MT3 1.8B** (`tencent/Hy-MT3-1.8B-GGUF`, Q4_K_M, ~1.35 GB, Apache-2.0, 102 languages) and **Hy-MT3 7B** (`tencent/Hy-MT3-7B-GGUF`, Q4_K_M, ~5.15 GB, Apache-2.0, 102 languages, dedicated `<|startoftext|>…<|extra_0|>` prompt template) on the bundled `llama.cpp` b12317 runtime alongside backward-compatible **Hy-MT2 1.8B**, with per-model download verification, disk-space guards, and model switching in Settings and the mode picker.
- Azure / Microsoft Foundry **MAI-Transcribe-2.5** (Public Preview, 65 languages, Fast REST endpoint) with parameterized `enhancedMode.model` selection and streaming-model rejection on the REST path.
- Alibaba Cloud Qwen **Qwen Audio 3.1 Realtime Flash** (`qwen-audio-3.1-realtime-flash`) sharing the Qwen 3.1 Realtime WebSocket protocol without requiring a workspace ID.
- New **Soniox** (`stt-rt-v6`, GA, 60+ languages) provider for realtime transcription and mid-sentence one-way realtime translation using HTTP `Authorization: Bearer` authentication, redirect rejection, empty-text-frame (`""`) EOF draining, control-token stripping (`<end>`, `<fin>`), and independent source/translation ledgers.
- New **Mistral Voxtral** (`voxtral-mini-transcribe-realtime-3-1`, Public Preview, 46 languages) provider for sub-500 ms realtime transcription using nested `session.update`, HTTP `Authorization: Bearer` authentication, redirect rejection, `input_audio.end` draining, and Apple/Hy-MT translation handoff.
- Updated four-language documentation, Keychain storage (`AirTranslate.Soniox`, `AirTranslate.Mistral`), readiness checks, API key views, pricing notes (`2026-12-24`), and regression tests.

### Fixed

- Removed the stream prefix from Soniox namespaced `itemID` values so source and translation updates pair onto the same caption line, finalize properly, and evict past the 256-item cap.
- Restored `selectedModel = .appleSystem` when switching from a transcribe-only engine (Mistral, Grok, Nari, or Apple Speech Only) to Soniox so direct translation is not silently disabled while preserving relaunch restore behavior.
- Replaced the hardcoded `"Hy-MT2"` missing-model error string in `HyMTTranslationService` with model-specific `HyMTCopy.required(for: model)`.

## 1.28.1 - 2026-12-23

### Fixed

- Added safe `deinit` resource teardown to `ProcessTapAudioCapture` and verified `OSStatus == noErr` before storing/removing Core Audio route-change listeners so partial registration failures never unregister invalid handles or leak resources.
- Kept `outputDeviceUID` as the single source of truth in `OpenAIRealtimeAudioOutput` and `TranslatedSpeechOutput` (`SpeechDevicePlayer`), re-resolving it on `.AVAudioEngineConfigurationChange` so disconnecting an external speaker cleanly falls back to System Default instead of throwing `wrongDevice`.
- Ensured `clearVisibleTranscript()` cancels active or queued caption replay immediately via `resetLiveSessionState(clearsVisibleLines: true)`.
- Excluded `AppText.translationCancelled` placeholders from non-Gemini saved translation files and rolled back previously written files in `saveVisibleTranscript()` if a subsequent write fails.
- Added a `replayGeneration` guard, post-wait line existence check, and 120-second defensive ceiling on replay wait loops so stale or stalled replay tasks can never clear newer replays or permanently mute live dubbing.

## 1.28.0 - 2026-12-23

### Added

- Opt-in **System-Wide Audio Tap (Includes Calls)** in **Settings > Audio** (off by default) using a Core Audio process tap so FaceTime and iPhone calls answered on the Mac can be captioned while excluding AirTranslate’s own audio. Includes process-list listener `OSStatus` checks with bounded exponential-backoff retry and deterministic regression tests. ([#30](https://github.com/himomohi/AirTranslate/issues/30), [#31](https://github.com/himomohi/AirTranslate/pull/31))
- **Speaker** output device selection in **Settings > Output**, routing Apple, Gemini TTS, MAI Voice, and OpenAI realtime speech outputs to the chosen speaker with automatic fallback when a device disconnects. ([#25](https://github.com/himomohi/AirTranslate/pull/25), [#32](https://github.com/himomohi/AirTranslate/pull/32))
- Minimalist icon-first **Save Transcript**, **Clear**, and per-card **Replay** controls on the caption board, localized in English, Korean, Japanese, and Simplified Chinese. Replay waits for pending speech and automatically clears when playback ends. ([#32](https://github.com/himomohi/AirTranslate/pull/32))

### Fixed

- Extracted Gemini TTS WAV audio from Interactions API `steps[].content[]` (retaining `output_audio` as a fallback). ([#32](https://github.com/himomohi/AirTranslate/pull/32))
- Recovered recent non-current Apple lines left untranslated when the translation queue becomes idle, once per source text. ([#32](https://github.com/himomohi/AirTranslate/pull/32))
- Bounded Gemini Live long-session caption updates with a 4,000-byte rollover while retaining earlier fragments in completed rows for transcript exports. ([#32](https://github.com/himomohi/AirTranslate/pull/32))
- Moved the caption board Save/Clear action bar cleanly above the scroll viewport and fade mask so it never overlaps the first caption card’s Replay button.
- Refreshed `docs/assets/airtranslate-workspace.jpg` and added Before / After comparison card `docs/assets/airtranslate-1.28.0-before-after.png`.

## 1.27.4 - 2026-12-12

### Fixed

- Isolated `SFSpeechRecognizer.requestAuthorization` behind a `nonisolated` boundary so background TCC callbacks no longer trigger a Swift 6 `@MainActor` crash when requesting speech recognition access.
- Raised Apple live speech input queue capacity (`analyzerInputBufferLimit = 256`, `reusablePCMBufferCount = 320`) so startup ScreenCaptureKit audio bursts and cold model initialization no longer trigger fatal backpressure errors, and localized the backpressure message in Korean.
- Cross-checked `SpeechTranscriber.installedLocales` when `AssetInventory.status(forModules:)` reports `.supported` after `AssetInventory.release(reservedLocale:)`, preventing false language-pack download prompts and restoring installed-locale discovery for Apple auto-detection.

### Changed

- Added **AirTranslate > Check for Updates…** to the macOS menu bar to open the update popover and check immediately from anywhere in the app.
- Added automatic throttled update re-checks (every 6 hours) when returning to a long-running AirTranslate window, without interrupting an available, downloading, or ready update.
- Upgraded the bottom-left update indicator into a live status pill that clearly distinguishes **Update available**, **Downloading…**, **Restart ready**, and **Updating…**, and promoted **Download Only** to the primary button when captions are on screen for review.
- Refreshed `docs/assets/airtranslate-workspace.jpg` and added Before / After comparison card `docs/assets/airtranslate-1.27.4-before-after.png`.

## 1.27.3 - 2026-12-12

### Changed

- Choose **Update and Restart** to download, verify and install in one action when idle with an empty caption board. **Download Only** keeps translation running. New captions or an active session stop the automatic restart.
- AirTranslate checks the current speech recognition permission before requesting it. Simultaneous requests share one prompt. Revoked permissions remain revoked.
- If an update changes a certificate-signed app’s signing identity, choose whether to keep the current version or continue once. Open-source builds still work without a developer account. macOS may request access again after a build changes.

## 1.27.2 - 2026-12-12

### Added

- Choose **Update and Restart** after downloading a verified update. AirTranslate closes before the new version opens, preserving normal single-instance behavior.
- A one-time helper checks the bundle identity, version, build, signature and macOS compatibility, then swaps the apps at the installation location. It removes the previous app after launch is confirmed and offers retry or recovery if macOS blocks the launch.
- Restart is unavailable during capture, paused translation and pending model downloads. Manual installation remains available through **Open Installer**.

Users on 1.27.1 or earlier need to install this release manually once.

## 1.27.1 - 2026-12-12

### Fixed

- The Apple Mode picker now shows Realtime as selected when it is active. Select the waveform to return to Realtime after using Quality first or Fast Captions.
- Floating captions keep the next translation when a late correction arrives for the previous line. Withdrawn speech corrections no longer return after the reading interval.
- When Apple confirms the words of a line while its translation is still in progress, the next speaker can start without cutting off the end of that translation.
- Floating captions in Apple Realtime can show recently completed lines in order when speech recognition runs ahead of translation.
- The default floating window fits two lines of previous dialogue at the same window height. A completed translation waiting for a reading pause can move into that space when the next speaker starts.
- Korean captions keep “다 왔어요.” on one line when it fits and avoid splitting phrases such as “바다 위” in punctuated sentences.
- Apple’s default realtime mode can request a short question or exclamation as soon as a clear ending arrives and the translation queue is free. The final recognition still takes precedence.
- Time spent redrawing the window now counts toward the wait for a pause in speech and the reading interval between captions.
- The main caption view displays new words at full contrast without a second animation delay.
- OpenAI realtime translation sends the supported input transcription, noise reduction and target language fields. When a provider rejects a recognized setting, the app can identify that setting without displaying raw server text. Source-only transcription keeps its existing configuration. [#29](https://github.com/himomohi/AirTranslate/issues/29)
- The Engine Hub **Ready** filter and workspace presets account for the selected model, local assets, language support and provider configuration.
- Saved Transcripts opens in a resizable window. The two editors stack when the window is narrow. [#27](https://github.com/himomohi/AirTranslate/issues/27)

### Changed

- The main window still shows 12 turns by default. Choose 30, 60 or all turns in Transcript settings, browse earlier pages during capture and return to live captions. [#26](https://github.com/himomohi/AirTranslate/issues/26)
- Search saved titles or include source and translated text. Use ⌘G to jump to the next match in the selected transcript.
- The status control shows elapsed time to the first source caption and translation, plus the first local translation queue wait. Permissions settings identify the running app and distinguish silent input from missing samples.
- For long OpenAI, Gemini and Qwen captions, the app can reuse the visible portion of the unchanged language when the other language updates.
- Long sessions skip Hy-MT2 glossary and history processing when another engine is selected. Hy-MT2 still uses the two most recent matching sentences in their original order.
- Cohere writes audio features directly into the Core ML input, reuses decoder buffers and skips token selection during fixed prompt steps. Audio windows and final decoding rules are unchanged.
- Cohere can optionally preview stable words with Apple translation when using fast captions and a fixed input language. The option starts off. Saving and speech output still use confirmed translations only.

## 1.27.0 - 2026-12-11

### Changed

- Redesigned the Focus Stage, top bar, bottom console, and Engine Hub around a minimalist, icon-first layout while keeping full hover tooltips and VoiceOver labels:
  - Collapsed the idle readiness strip into a 3-icon status capsule, simplified quick presets into a single-row 1-word pill dock (`Apple`, `Cohere`, `Gemini 4`, `Transcribe`), and replaced redundant ready-state prose with a circular primary Play button.
  - Replaced idle header text chips, Apple Quality/Fast text segments, and console Start/Audio/Output text labels with compact SF Symbol icon controls (`58pt` Play capsule, `82pt` audio/output segmented pickers, circular warning icon badges).
  - Converted Engine Hub filter tabs and per-card readiness badges into semantic SF Symbols in single-row cards with a `key.fill` API key shortcut in the footer.
- Added Before / After visual comparison card (`docs/assets/airtranslate-1.27.0-before-after.png`).

## 1.26.0 - 2026-12-11

### Added

- Declarative workspace readiness checklist (`Mac Audio`, active engine, floating caption status), single primary recovery/start CTA, and four one-click workflow presets (`Apple On-Device`, `Cohere 2.0`, `Gemini 4 Live Translate`, `Gemini Transcribe Live 1`) in the idle Focus Stage.
- Secondary **Relaunch** action inside permission recovery overlays so newly granted macOS Screen Recording permissions take effect cleanly.
- **Ready** filter tab and per-minute price summary footer inside the Engine Hub (`ProcessingModePicker`).

### Changed

- Widened the Engine Hub popover from `450pt` to `520pt`, refreshed `ProcessingModeInfo.pricingCheckedOn` to `2026-12-11`, and redesigned `docs/index.html` with a Studio Obsidian dark-canvas layout and interactive readiness/engine preview workbench.

## 1.25.0 - 2026-12-11

### Changed

- Gemini Live source transcription now uses `gemini-transcribe-live-1` with per-turn Verbatim captions, replacing `gemini-3.5-transcribe-live` while keeping Gemini 4 Live Translate unchanged.
- Saved `gemini-3.5-transcribe-live` selections migrate automatically to `gemini-transcribe-live-1`.
- Centralized provider Keychain reads in `APIKeyStoreCache` and capture pause/resume state handling in `CaptureControlState`.

## 1.24.0 - 2026-12-08

### Added

- Added Cohere live caption pacing with Model Recommended, Fast Captions, and Final Captions Only. The recommended setting shows early captions with Nano and final captions with the Full model.
- Choose automatic detection or any of Cohere’s 14 supported input languages for live captions. Choose Clean or Verbatim for a local file independently of the live session.

### Changed

- Fast Cohere captions show text while speech continues and update the same line when the result is finalized. Translation and transcript saving use the finalized text.

## 1.23.0 - 2026-12-08

### Added

- Optional local Cohere Transcribe 2.0 for live captions and local audio files in 14 languages. Choose a downloadable Nano or Full model, automatic input-language detection, and Clean or Verbatim transcription. Live captions can also use Apple on-device translation.

### Fixed

- Cohere model checks stay consistent when multiple settings views open. Quitting preserves confirmed captions while discarding callbacks from the stopped session.
- Quitting after a local Cohere or Hy-MT2 session no longer creates a second copy of a saved transcript.
- When quitting after stopping a Hy-MT2 session, AirTranslate now waits for audio capture and local model cleanup to finish. ([#24](https://github.com/himomohi/AirTranslate/issues/24))

## 1.22.0 - 2026-12-03

### Added

- Upgraded Gemini Live speech translation to `gemini-4-live-translate`, preserving instant speaker voice replication by default and adding an optional preset voice selector (`speechConfig`) in Settings > General.
- Added Vietnamese (`vi-VN`) as a source and target language ([#22](https://github.com/himomohi/AirTranslate/pull/22) by @kwanLeeFrmVi).

### Changed

- Automatically migrate saved `gemini-3.5-live-translate-preview` preferences to `gemini-4-live-translate`.
- Wrapped Saved Transcripts header actions onto a second row on narrower windows ([#23](https://github.com/himomohi/AirTranslate/pull/23) by @kwanLeeFrmVi).
- Long caption cards render the visible end of a transcript without scanning the full text. Comparing long speech revisions also does less work when the passages share few words.
- VoiceOver reads each caption card's original and translated text. Library search limits editing and export to records in the results.
- The library reads its list when opened. On-device transcript cleanup splits long lines into smaller passages and preserves edits made while cleanup is running.

### Fixed

- Apple captions preserve the first translation of consecutive short utterances and keep late caption corrections in their original row and queue position.
- Saving a record detects changes another app made after the record was opened and keeps the draft available. If writing the translation fails after the original was written, AirTranslate attempts to restore the original file.
- An unreadable record leaves the open draft in place. Library deletion skips folders and symbolic links, and the screenshot demo uses a separate temporary library.

## 1.21.0 - 2026-11-28

### Added

- Local latency trace diagnostics (`AIRTRANSLATE_LATENCY_TRACE=1`) emit opaque `session_id` and `line_id` UUIDs across caption presentation and translation stages on a serial `.utility` write queue without recording transcript text, and `script/summarize_latency_trace.py` computes `first_source_to_translation_ms` for matched `(session_id, line_id)` pairs.
- Added generation-guarded next-utterance audio prefetching for Gemini TTS and MAI Voice speech synthesis.

### Changed

- Overlapped session warmup, speech recognizer startup, and audio capture startup when starting capture. `AppleTranslationService` caches ready session keys per language pair and quality strategy and runs its one-time warmup translation for ready pairs in both Quality First and Fast Captions modes; Hy-MT2 preloads its local model during session warmup; and Apple Speech installed-locale checks run concurrently.
- Tightened Fast Captions recognition cadence (`0.16s`) and initial short-phrase quiet fallback (`0.15s`), bypassed idle and finalized-request translation debounce delays, cancelled superseded active partial translations when newer utterances arrive, and reused matching completed translations on finalization without re-translating.
- Replaced `TranslationSegmentCache` with an O(1) LRU cache retained across capture start/stop until language, engine, or protected-term settings change (excluding Hy-MT2), added O(1) caption line ID lookup, avoided off-main-actor hops for short transcript preparation while coalescing larger payloads, and precompiled hot-path normalization and lint patterns.
- Improved local Hy-MT2 translation by moving model loading, prefill, and token decode onto a dedicated serial queue with cooperative cancellation, FIFO waiter scheduling, KV-cache prefix reuse across consecutive prompts, and coalesced main-actor progress updates.
- Cached macOS Keychain API-key state in memory across all nine provider key stores, switched OpenAI/Gemini/Meta saves to `SecItemUpdate` + `SecItemAdd`, and unified non-interactive `LAContext` reads.
- Reduced audio and realtime transport overhead by computing input audio levels with Accelerate/`vDSP` without per-callback heap allocations, moving ScreenCaptureKit `.screen` callbacks to a dedicated utility queue, throttling UI audio-meter updates (`>= 1 dB` deadband / `<= 15 Hz` while keeping threshold crossings and `>= 6 dB` jumps immediate), replacing polling loops in realtime engines with condition waiters, enforcing monotonic audio pacing in Qwen and Grok realtime sessions, and bounding chunked HTTP reads in MAI Voice output.
- Split caption board, floating caption window, and console audio-meter views to isolate frequent audio-level and status updates, added a bounded history layout cache for previous floating captions, and skipped feed line-frame measurement when following the latest captions.

### Fixed

- Fixed a startup handshake send-queue race in Gemini Live and Meta Voice realtime sessions so pre-setup audio respects handshake ordering.
- Hardened OpenAI translation, Jev transcript selection, and realtime WebSocket `URLSession` instances with ephemeral configurations and HTTP redirect rejection, synchronized `TranslatedSpeechOutput` utterance state with locking, guarded `GeminiSpeechOutput` active-player callbacks, and bounded `OpenAIRealtimeTranscriber.stop()` waits.

## 1.20.0 - 2026-11-22

### Added

- Apple Mode has a **Quality First / Fast Captions** switch in the main window. During capture, a selection applies to the next capture. Fast Captions uses a shorter recognition context and realtime translation for earlier drafts, with a possible accuracy trade-off.
- **Set Up Permissions** checks the requirements for the selected input and engine. It skips permissions that are already allowed and helps resume setup after a visit to macOS System Settings.

### Changed

- AirTranslate makes one short warm-up translation per ready language pair for Quality First and Fast Captions. Fast Captions shortens the wait for the first short phrase.

### Fixed

- A single **Screen & System Audio Recording** row shows the screen recording check used for Mac audio. The main window reports when it is waiting for playback and when it receives Mac audio. This resolves [#19](https://github.com/himomohi/AirTranslate/issues/19).

## 1.19.0 - 2026-11-22

### Added

- The bottom-left corner of the main window shows the installed version and flags a new stable release. Open the version menu to check again, read the release notes, or download the official DMG. AirTranslate verifies the download against GitHub’s SHA-256 digest before opening it for installation in Finder.

## 1.18.1 - 2026-11-22

### Fixed

- Fixes startup failures when macOS blocks the local translation framework in the signed DMG or ZIP. The release links llama.cpp into the app and omits absolute build-machine source paths. The app features and system requirements are unchanged from 1.18.0.

## 1.18.0 - 2026-11-22

### Added

- Optional local Hy-MT2 1.8B translation: download verified Q4_K_M weights (1.13 GB) in Settings > General, then translate Apple Speech captions on this Mac without an API key or a translation server. Includes download progress/cancellation, model removal, and a local text translation check. Existing defaults are preserved.
- Optional local translation terminology and recent caption context. Acronym terms normalize matching phonetic spellings in translation input while preserving the recognized original; deterministic decoding reduces variation in repeated short translations.
- Adaptive floating-caption backdrop styles (`Frosted Glass`, `Cinema Dark`, and `Transparent`) for high contrast over bright content, plus a hover mini-HUD on the floating caption window for pause/resume, copying the latest caption, cycling display mode, adjusting font size, switching backdrop, and closing.
- Categorized Engine & Voice Hub popover with `All`, `On-Device`, and `Cloud` filters, separating on-device, cloud realtime translation, and cloud transcription + local translation engines alongside model, voice, and API key shortcuts.
- Search, type filtering (`All`, `Original + Translation`, `Original`), and Markdown (`.md`) / plain-text (`.txt`) export in Saved Transcripts, plus an interactive Terminology Chip Editor (with direct list editing toggle) for Apple Translation and Hy-MT2 terms.

### Changed

- Redesigned the main window around a Focus Stage single-feed layout: interactive language pair and swap controls in the stage header, single-row bottom glass console kept uncollapsed down to 840pt width (including the 900pt default window), turn cards with timestamps and a live accent bar without repeated per-turn headers, and isolated `SessionAudioWaveform` rendering so audio-level updates do not re-evaluate the entire console bar.
- Redesigned the Menu Bar panel into a 2×2 Control Center–style tile grid with quick audio-input source switching (`PC Audio` / `Microphone`) and compact caption format controls.
- Streamlined Settings with an API key count badge in the sidebar and collapsible sections for inactive Apple Translation options and audio-file transcription tools.

### Fixed

- Hy-MT2 Stop now closes recognition input and drains pending translations for up to 25 seconds. Only completed results are saved; timeouts, failures and termination discard incomplete streamed fragments. Receiving captions also clears a stale silence status.
- Stopping Azure MAI capture from the macOS capture menu now waits for final transcription and queued translations, matching the app's Stop action.
- Azure MAI saved transcripts retain every finalized translation and exclude unfinished source drafts.
- EmbeddingGemma file transcription checks installed models after live capture ends when Settings was opened during capture, including interrupted model checks.
- Missing or unreadable audio files show audio recovery guidance instead of asking users to download the transcription models again.

## 1.17.0 - 2026-10-23

### Added

- Settings > General adds optional EmbeddingGemma 2 file transcription using the independent public reader v2 reproduction. It runs locally on Apple Silicon with macOS 27 or later, supports English audio files up to 60 minutes / 2 GB, and works separately from live captions. It does not restore punctuation or capitalization, translate audio, or identify speakers.
- A frozen audio encoder produces time-based representations; a trained reader compares them with English word embeddings and blank, then CTC decoding produces the transcript. The original experiment's code and reader weights are not public, so this option uses separately released models and does not promise the original "one hour in about 13 seconds" result.
- Models and supporting data download from Hugging Face only after choosing Download models (about 935 MB). Files use a pinned revision with size and SHA-256 checks. At least 2 GiB of free space is required for installation; first model loading and local compilation can take additional time and space. Audio and transcript results are never uploaded by this option, and no API key is needed.
- File transcription includes progress, cancellation, transcript copying, UTF-8 text export, and the selected audio's length and processing time for the current run. Cancellation waits for an active model call to finish before discarding the result.

### Availability

- AirTranslate still requires macOS 26 or later; only the new Core AI transcription option requires Apple Silicon and macOS 27 or later. Existing Apple and cloud workflows, caption controls, and the transcription/translation stability improvements introduced in 1.16.0 remain available.
- DMG and ZIP builds are ad-hoc signed and are not Apple-notarized. See [the method, setup and limitations](docs/embeddinggemma-transcription.md) before using the experimental option.

## 1.16.0 - 2026-10-04

### Added

- Floating-only mode starts or resumes capture and minimizes the main window only after capture is running. Menu-bar and app-menu controls provide start/stop and pause/resume. Startup failures keep the main controls available.
- Previous-caption history shows one prior block for up to eight seconds and two lines, with Reduce Motion support.
- Experimental, opt-in Jev selection chooses among Apple final recognition candidates before translation. Candidate text and recent transcript context go directly to TypeSafe with the user's Keychain-stored key. Requests add API usage and up to 1.2 seconds of response waiting, with original-text fallback on uncertainty or failure.
- Apple text translation offers Realtime and Quality first choices plus protected terms on macOS 26.4+. Failed quality-first requests fall back to realtime for that language pair until restart. If Apple changes a registered term, the affected segment remains in its original language.

### Changed

- Reading older captions pauses automatic scrolling. Returning to the latest captions resumes following, and the main window retains the reading position when minimized or hidden.
- Current floating captions keep their position without repeated replacement fades. Bounded layout reuse and processing only the visible text reduce repeated formatting of long transcripts.
- The minimized main window skips caption display work. Closing floating captions also stops their display timers and layout work while recognition and translation continue.
- Main-window, menu-bar, and keyboard controls share capture availability and preparation, finishing, and reconnecting states. Caption display mode and font-size controls are shared across menus.
- Apple transcription retains surrounding recognition context. Short, changing fragments wait for a quiet interval after the last text change, while complete phrases can proceed sooner; punctuation-only results do not trigger translation.
- On macOS 27, Apple speech input adapts differing PCM formats while preserving the existing 16 kHz mono path.
- Source builds now require Xcode 27, the macOS 27 SDK, and Swift 6.4 or later. The app's minimum runtime remains macOS 26.

### Fixed

- Matching interim and final transcripts reuse the in-flight translation, and identical results are not applied twice.
- Revised final text supersedes stale interim translation. Late results and errors from stopped sessions cannot overwrite a restarted session, while repeated phrases in distinct utterances keep their order.
- Apple-finalized speech is retained when recognition advances to a new utterance, including when Apple confirms the previous segment without sending a separate final-text event. This avoids losing or duplicating the previous segment.
- Reopening floating captions restores the latest available text without retranslating it. Corrected source text no longer leaves an outdated translation visible past its hold period, and interim text is not duplicated on reopening.
- Closing floating captions automatically restores only the main windows minimized by floating-only mode, including when closed during minimization. Explicitly opening the main window brings it back to the foreground.

## 1.15.0 - 2026-10-02

### Added

- Optional MAI-Transcribe-2-Streaming transcription through Microsoft Foundry, with intermediate source captions and Apple translation of finalized text. Configure the resource endpoint, resource key, and deployment name in API Keys.
- MAI-Voice-2.1 and MAI-Voice-2.1-Flash translated speech through OpenRouter, with a separate Keychain entry and voices matched to the target language. Korean is supported; Japanese is currently absent from the provider's voice catalog.

### Fixed

- Stopping Azure capture waits for the last finalized translations within a bounded timeout before ending the session.
- Empty final Azure results remove provisional captions from both the main workspace and floating captions.

## 1.14.2 - 2026-09-24

### Changed

- The main model picker now separates realtime translation, realtime transcription, and translated-speech synthesis according to provider documentation and AirTranslate's actual API workflows. Gemini TTS stays in the separate translated-speech selector and is used only for text translation.
- Qwen Audio 3.1 Realtime Plus is described as a full-duplex voice-conversation model that receives translation instructions from AirTranslate, distinct from Qwen3.8 LiveTranslate's dedicated realtime translation workflow.

## 1.14.1 - 2026-09-24

### Fixed

- Gemini 3.8 Flash TTS and Flash-Lite TTS now appear in the Gemini model menu on the main workspace and update the saved translated-speech preference independently of the realtime model.
- The main picker keeps the selected realtime model and translated-speech model visibly separate; Gemini TTS remains available only to text-translation workflows while realtime providers use native audio.

## 1.14.0 - 2026-09-24

### Added

- The bottom-right mode control now opens a provider and model picker so the active provider's model can be changed directly from the main workspace.
- The main picker exposes model choices for Apple, OpenAI, Gemini, Qwen, and Nari, including Qwen Audio 3.1, Gemini Live and TTS, and Nari GA options where applicable.

### Changed

- The console badge now shows the selected model name instead of only the provider name, while keeping the key-aware provider list and Settings shortcuts in the same popover.
- Translated speech model selection is available beside the provider model choice when the active workflow can use local Apple or Gemini TTS output.

## 1.13.0 - 2026-09-24

### Added

- Translated speech output can now use Google Gemini 3.8 Flash TTS or Gemini 3.8 Flash-Lite TTS as user-selectable alternatives to the default Apple system voice.

### Changed

- Gemini speech output uses the saved Gemini API key from macOS Keychain, speaks only stable translated text, and stays disabled for realtime audio providers that already produce their own speech.

## 1.12.1 - 2026-09-23

### Fixed

- AirTranslate now declares itself as a single-instance macOS app so launching it again does not create parallel app processes.

## 1.12.0 - 2026-09-23

### Added

- Qwen LiveTranslate can use `qwen-audio-3.1-realtime-plus` as an alternate realtime model while preserving the existing Qwen3.8 default and saved model choice.
- Settings > General includes Qwen Audio 3.1 ASR Flash Filetrans for asynchronous transcription from a user-provided public HTTPS audio URL. QwenCloud fetches that URL; local audio-file uploads are not supported by this workflow.

### Changed

- Qwen model details explain the Realtime Plus workflow and direct users to the current Singapore console for its usage-based rate.
- Qwen Audio 3.1 Realtime Plus and Filetrans use the Singapore API key without a workspace ID; Qwen3.8 LiveTranslate continues to require the workspace ID.
- Qwen setup and privacy documentation describe the realtime and file-transcription data paths separately.

## 1.11.0 - 2026-09-20

### Added

- Qwen LiveTranslate uses `qwen3.8-livetranslate-flash-realtime` for microphone or Mac-audio translation with a Singapore workspace API key and workspace ID. Keys stay in a dedicated macOS Keychain item; selected audio goes directly to Alibaba Cloud Singapore.
- Qwen returns original transcripts and translated captions with automatic source-language detection. Speech output is optional, starts off, and has an independent saved preference.
- Floating-caption Settings adds five text styles, typography and color controls, width, ordering, and sample previews without recording.

### Changed

- A key-aware mode picker shows provider availability, per-row settings shortcuts, and model/pricing information; the API-key screen uses consistent provider rows and concise information icons.
- OpenAI Audio combines translation and source transcription in one provider entry while preserving language and output preferences.
- Floating captions display text only, without background, border, toolbar, status text, or hover resize affordances. Controls remain in Settings, the main window, and the menu bar.

### Fixed

- Qwen stop and system-capture termination drain final captions before closing the active session.
- Empty Qwen final results retract provisional text from the main and floating captions. File saves and periodic checkpoints contain confirmed Qwen results only.

## 1.10.0 - 2026-09-18

### Added

- Optional Grok STT uses SpaceXAI (xAI) Grok Voice Transcribe 2.0 for microphone or Mac-audio transcription.
- API Keys includes a dedicated SpaceXAI (xAI) entry; keys are stored separately in macOS Keychain and audio goes directly to xAI only when Grok capture starts.

### Changed

- Grok starts with original-only captions and automatic spoken-language recognition. Existing Apple defaults and other provider settings remain available; Apple Translation can be enabled separately.

### Fixed

- Grok final-response handling avoids duplicating completed utterances, including Japanese utterances joined without spaces.
- Saved Grok transcripts exclude provisional captions and translation-status messages.
- Switching away from Grok clears its missing-key notice while preserving unrelated errors.

## 1.9.2 - 2026-09-16

### Fixed

- Fixed translation language-pack downloads in Settings > Assets by using Apple's in-app language download approval flow instead of a session restricted to already-installed languages (Issue #14).
- Refresh asset availability after downloads and allow retry after cancellation or failure.
- Keep download completion tied to the requested language pair so an outdated request cannot start capture with a different selection.

## 1.9.1 - 2026-09-16

### Added

- Added precise #RRGGBB color-code input with keyboard Apply for caption text and background colors.

- Added a resizable floating caption window that can be adjusted in both width and height.
- Added visible hover affordances for moving and resizing floating captions.
- Added custom floating-caption font sizing while keeping the existing preset sizes.
- Added floating-caption text color, background color, and background opacity controls that do not fade caption text.
- Added persistence and reset behavior for floating-caption window and style preferences.

## 1.9.0 - 2026-09-16

### Added

- Added optional Nari STT with Qwen3-ASR realtime transcription. It sends microphone or Mac audio to Nari only after the user selects Nari STT and configures a Nari API key, then uses the existing Apple Translation workflow when translation output is enabled.
- Added Nari model selection for the current GA STT IDs `qwen3-asr-fast` and `qwen3-asr`. Model availability, limits, and paid-credit requirements follow Nari's current provider documentation and account state.
- Added Nari source-language handling with manual source language selection and Nari-specific automatic spoken-language detection for supported languages, including Korean.

### Changed

- Redesigned API key settings around provider rows for OpenAI, Gemini, Meta, Azure, and Nari, with saved/setup status, active-engine context, provider icons, key-console links, and a Keychain information popover.
- Selecting Nari STT starts in original-only transcription by default. Users can switch to translation output when the selected or detected source language is available in AirTranslate's Apple translation workflow.
- New Nari selections use the GA Fast model with a paid-credit notice. Saved Free Public Beta model choices are preserved and blocked from starting, without automatic migration to a paid model; Settings > General provides an explicit GA model selection to resume.
- Refocused localized README files around the current product, download path, engine table, privacy boundary, and documentation links. Release chronology now lives in this changelog and `Release/VERSION-HISTORY.md`.
- Updated public release metadata and README download links for 1.9.0/build190.

### Fixed

- API key presence checks include Nari without reading secret data or allowing Keychain authentication UI during startup status refreshes.
- Nari session lifecycle handling preserves completed source captions across pause, stop, reconnect, and queue-limit failures while avoiding automatic replay of unfinished audio.
- README provider wording now distinguishes a configured key from verified external service authorization.

## 1.8.0 - 2026-09-08

### Added

- Azure MAI is available as a preview transcription engine. It sends 5-second audio segments to Azure Speech MAI-Transcribe-2 only after the user configures an Azure Speech endpoint and API key, then uses Apple Translation for captions.
- Focused Apple caption pipeline tests now cover audio-segment metadata, repeated final utterances, stale recognition rejection, bounded partial translation requests, and Stage rewrite presentation.

### Changed

- Transcript file saving is now opt-in. **Save Transcript Files** is off by default, so Stop and app quit do not create transcript `.txt` files unless the user enables file saving in Settings > Transcript.
- Apple Mode now carries audio range, segment revision, and final-result metadata through recognition, translation, display, and saving so short final utterances and repeated sentences remain distinct.
- Stage captions publish the first text and appended text immediately, while non-prefix rewrites are held briefly and replaced in one piece to make live captions easier to read. Floating-caption stale translation expiry is now calculated from the request deadline instead of a delayed task start.

### Fixed

- Apple final results can now restore prepended words that were missing from an earlier partial result without losing the utterance or merging it with a later repeated sentence.
- Copy controls for transcript panes are reachable by keyboard and accessibility focus, even when the pointer is not hovering over the pane.

## 1.7.1 - 2026-09-02

### Added

- Caption Stability (Responsive / Balanced / Steady) and Caption Alignment (Center / Left) controls in Settings and the menu bar for the floating caption window.

### Changed

- Floating captions reserve a fixed caption height and fade replacement text in one piece so the source line does not jump or re-center on every update.

### Fixed

- Floating translations no longer rewrite or flicker on every recognizer revision. The overlay holds the previous translation until a new one is ready, and wraps to the measured window width.

## 1.7.0 - 2026-09-02

### Added

- Meta Scribe mode powered by Muse Voice Transcribe adds realtime transcription, speaker labels, and 25-language code-switching before AirTranslate's existing translation layer.

### Changed

- Redesigned the whole app around a "Stage & Console" layout. The main window no longer uses a settings sidebar: live captions fill the window as turn-based blocks (source line above a larger translated line, speaker chip when available, newest turn anchored just above the console), and a floating console bar at the bottom holds Start/Stop with a live audio meter, Pause, audio source, language route, output mode, voice output and volume, and the active engine badge. On narrow windows the secondary controls collapse into a More menu.
- Introduced a shared design system (adaptive "Air teal" accent, listening/paused/stopped state colors, layered surfaces, a typography scale for captions and UI, spacing/radius/elevation/motion tokens) applied consistently across the main window, Settings, transcript library, floating captions, and menu bar, in both light and dark appearance.
- Keyboard focus now uses an accent-colored focus ring across custom controls, the Start button receives initial focus, and session-locked controls are shown dimmed with a single lock indicator while remaining fully described to assistive technologies.

### Fixed

- Apple default mode no longer slows down over long sessions. Previously the entire transcript accumulated into one caption line, so every recognition update re-normalized, re-segmented, and re-laid-out the whole session's text on the main thread. Apple mode now rolls the live line over into a new turn block after roughly 600 committed characters (or a shorter block after a long silence), with a replay guard so late final results that revise an already-rolled sentence are merged instead of duplicated. Saved transcripts and the library still contain the full session text across all blocks.
- The Stage could go blank after a long session or a stop/start cycle. The transcript feed now renders the most recent turn blocks (12) with a plain stack instead of a lazy stack, which fixes the disappearing captions and keeps rendering cost constant regardless of session length.

## 1.6.2 - 2026-08-27

### Fixed

- Screen Recording access is now requested only on the first necessary attempt. Later capture failures direct the user to macOS Privacy & Security settings instead of repeatedly opening the system permission prompt.
- Clarified recovery for TCC identity conflicts: remove or archive older AirTranslate copies and differently signed builds that share `dev.appcaster.AirTranslate`, then keep and launch only the intended installation before checking its permission state.
- Documented that the public ad-hoc signed DMG and ZIP do not provide stable TCC permission inheritance across updates; users may need to confirm the newly installed build in System Settings.
- Removed the hidden Settings Scene's segmented `Picker` from the capture-start state transition. Changing that hidden control to disabled could enter an AppKit focus-navigation/AttributeGraph loop and make the top Gemini Live Start control appear stuck; capture startup can now continue without that hidden settings control participating.

## 1.6.1 - 2026-08-27

### Fixed

- Fixed the top Start control so it begins a Gemini Live capture using the selected Gemini mode instead of being blocked by the workspace state.
- Avoided the macOS SwiftUI/AppKit `NSSegmentedCell` disabled-state focus cycle that could drive AttributeGraph CPU use near 100% while a capture starts; locked segmented controls now keep their visible state while ignoring interaction.
- Replaced transient start-error overlays with an in-window recovery message that offers the relevant API-key Settings, macOS Privacy Settings, or retry action.
- Clarified privacy guidance for the current signed app build: keep the active copy, refresh the affected macOS permission once when necessary, then quit and relaunch instead of routinely resetting all TCC grants.

## 1.6.0 - 2026-08-27

### Added

- Added optional Gemini 3.5 Transcribe Live for source-only captions with automatic spoken-language detection. It remains opt-in and requires a user-provided Gemini API key.

### Changed

- Gemini Live sessions now interpret finished state, reuse session-resumption handles during scheduled refreshes, respond to GoAway reconnection recommendations, compress retained context, and send audio in 40 ms chunks to keep long-running capture responsive.
- The smallest supported workspace and Settings layouts now reflow controls without clipping, and every transcription mode uses the same original-only output contract.

### Fixed

- Source-only transcription no longer exposes translated-voice controls or a target-language route that does not apply to the active mode.

## 1.5.1 - 2026-08-09

### Added

- Added per-permission rows with available status or System Settings verification guidance, focused settings actions and refresh, translation-asset progress/error/retry states, and app version/build details.

### Changed

- Redesigned the main workspace, sidebar, menu bar, floating captions, transcript library, and all Settings panes around one minimal visual system for spacing, icons, surfaces, selection, and hover feedback.
- Settings now explain saved-versus-replacement API keys, show a floating-caption preview that follows the selected display mode, and make control dependencies easier to understand.
- Improved keyboard navigation, selection identity, accessibility labels and values, and Reduce Motion behavior across the redesigned surfaces.

### Fixed

- Disabled the translated-voice volume control whenever voice output is unavailable or off, with an explicit explanation of the dependency.
- Consolidated API-key persistence behind the session store so Settings no longer performs duplicate Keychain writes.
- Made startup API-key presence checks noninteractive so an updated ad-hoc build cannot block the first app window while macOS protects an existing Keychain item.
- Made the About pane read version and build metadata from the running packaged app, even when another local AirTranslate copy shares the same bundle identifier.
- Made failed translation-language assets downloadable again and preserved each Settings pane's scroll identity while switching sections.

## 1.5.0 - 2026-08-02

### Added

- Added the optional `gpt-live-transcribe` GPT Transcription mode for source-language captions. It requires a user-provided OpenAI API key; Apple Mode remains the default local-first path.
- Added focused regression coverage for GPT transcription selection and restore behavior, session configuration locking, permission cancellation, external capture stops, and speech-input backpressure.

### Changed

- Apple Mode now treats a start attempt as one generation-scoped session: permission waits, warm-up work, and callbacks from an old attempt cannot alter a newer session.
- Settings remain locked while a capture start is in flight and are restored after a blocked, cancelled, or failed start.

### Fixed

- Fixed Apple system-audio sessions so an external user stop saves the transcript, releases the session state, and allows a clean restart.
- Fixed live speech input backpressure so audio is never silently discarded; the app stops with a visible controlled error instead.
- Fixed stale OpenAI and Gemini connection callbacks and provider errors from overriding the active session, and keep user-visible provider failures free of raw connection details.

## 1.4.2 - 2026-07-31

### Fixed

- Fixed local and release app signing so the signed bundle embeds the required microphone audio-input entitlement under Hardened Runtime.
- Fixed the privacy-reset helper to reset Microphone permission alongside the other AirTranslate capture permissions.
- Added a packaging permission check that verifies the release/debug entitlement split, embedded entitlement values, Hardened Runtime, and microphone usage descriptions.

## 1.4.1 - 2026-07-24

### Changed

- Translated speech output in Apple mode now waits for stable sentence boundaries during streaming and still speaks final translation text that arrives without punctuation.
- Dubbing progress is now tracked by a focused core helper so speech-output replay behavior can be tested independently from the main session store.

### Fixed

- Fixed Apple-mode translated speech repeating restored sentence tails after shorter streaming rewrites.
- Fixed translated speech replaying near-duplicate finalization variants or rereading text that was already visible when dubbing was enabled.
- Fixed short repeated suffixes such as repeated closing words being spoken again while still allowing legitimate repeated phrases later in the session.

## 1.4.0 - 2026-07-10

### Added

- Added 30-second in-session transcript checkpoints that update the same files without stopping capture.
- Added native macOS capture shortcuts for start/stop and pause/resume.
- Added focused regression coverage for long sessions, realtime transcript tails, provider retries, floating-window placement, and translated-speech backlog behavior.

### Changed

- Long Apple sessions now coalesce recognition and presentation updates automatically after 4,000 characters, move expensive translation preparation off the MainActor, and use a bounded LRU segment cache.
- Gemini Live now configures low-latency activity detection and buffers a bounded amount of audio while setup completes.
- OpenAI text translation now streams partial results, applies bounded request timeouts, and retries rate-limit or server failures once.
- Realtime translated audio and Apple speech output now bound stale backlog instead of drifting farther behind live captions.
- The main workspace, sidebar, menu bar, floating captions, and settings surfaces now use clearer state hierarchy, keyboard access, and reduced-motion behavior.

### Fixed

- Fixed suppressed realtime transcript tails and empty completion events losing the last recognized words.
- Fixed pause, stop, and app termination paths so pending caption text is flushed before saving.
- Fixed floating caption windows reopening outside the visible area after display changes.
- Fixed Gemini connection failures potentially exposing an authenticated WebSocket URL in user-visible error text.

## 1.3.6 - 2026-06-13

### Added

- Added Gemini 3.5 Live Translate mode for direct live audio translation with input and output transcripts.
- Added Gemini API key storage and missing-key guidance alongside the existing OpenAI key workflow.
- Added a compact LIVE Translation entry point for API-backed GPT and Gemini modes.
- Added sidebar voice-output controls with a single volume slider for translated speech.

### Changed

- GPT mode now uses the realtime translation path only and shows source transcript updates returned by the realtime session.
- API-backed modes now use a shared translated-audio output path and default voice output on.
- Apple basic mode keeps voice output off by default while still allowing users to enable it manually.
- Settings and sidebar mode controls were redesigned so Apple, GPT Realtime, and Gemini Live are clearly separated.

### Fixed

- Fixed the quick source-language button path so changing the source language no longer silently switches to Transcribe Only mode.
- Fixed GPT realtime translation sessions not showing the original transcript.
- Fixed translated audio playback so GPT and Gemini live modes output the translated voice through one speaker path.
- Fixed Apple basic-mode translated speech output lowering the Mac system volume.

## 1.3.5 - 2026-06-13

### Changed

- Saved transcript history now loads lightweight previews first and opens full text only when a transcript is selected.
- Realtime GPT transcript updates are coalesced to reduce MainActor and UI churn during long sessions.
- Realtime audio send backlog is bounded so stalled websocket sends cannot accumulate without limit.
- Capture start now waits for previous stop teardown before opening a new capture session.

### Fixed

- Very large transcript panes now render a bounded display tail even in standard session mode while preserving the full saved text.
- GPT translated audio output now decodes base64 audio on the audio queue instead of the MainActor path.

## 1.3.4 - 2026-05-26

### Changed

- Floating caption wrapping now scales with the selected text size so larger caption fonts keep more usable text on screen.

### Applied Pull Requests

- Applied `lidge-jun` / YEEE's PR #6, "fix: scale floating caption wrapping by text size", as the 1.3.4 user-facing floating-caption improvement.

## 1.3.3 - 2026-05-26

### Added

- Added a clearer Transcribe Only output mode that hides the translation pane and keeps the live workspace focused on the original transcript.

### Changed

- Floating captions now preserve readable line wrapping while streaming and stay original-only while Transcribe Only mode is active.
- Transcribe Only mode now keeps its hidden target language synchronized with the visible source language so changing the source language does not silently switch back to Translation mode.

### Fixed

- Prevented translation-only floating caption display choices from creating blank captions while Transcribe Only mode is active.

### Applied Pull Requests

- Applied `lidge-jun` / YEEE's PR #4, "fix: wrap floating captions while streaming", as part of the 1.3.3 floating-caption behavior.
- Applied `lidge-jun` / YEEE's PR #5, "fix: improve transcribe-only mode behavior", with follow-up fixes for hidden target-language sync and Transcribe Only floating-display limits.
- Included PR #7, "Release AirTranslate 1.3.3", by `himomohi` / Appcaster to ship the aligned version, release notes, and artifacts.
- Release preparation also includes `lidge-jun` / YEEE's PR #3, "docs: add repository structure guide".

## 1.3.2 - 2026-05-17

### Fixed

- Centered the empty transcript placeholder so the no-captions state no longer sits too high in the main workspace.

## 1.3.1 - 2026-05-16

### Changed

- Temporarily disabled Apple basic-mode source-language auto-detection while the mid-session language-switch behavior is improved.
- Added an in-app notice when the disabled auto-detect toggle is clicked.
- Updated release packaging metadata for the 1.3.1 hotfix build.

### Fixed

- Prevented previously saved auto-detect settings from enabling the feature in the current build.

## 1.3.0 - 2026-05-16

### Added

- Added input support for built-in, Bluetooth, and AirPods microphones.
- Added source-language auto-detection for Apple basic mode when the input stream makes source language inference possible.

### Changed

- Improved microphone pipeline handling for long-running sessions to reduce duplicate input spikes.

### Fixed

- Fixed unstable microphone source behavior that could duplicate incoming segments.
- Improved input handling when switching between system audio and microphone capture.

## 1.2.1 - 2026-05-14

### Changed

- Apple mode now resets GPT transcription and translation model state when selected.
- Apple and GPT mode switching now uses shared session helpers to keep visible mode and internal processing state aligned.

### Fixed

- Fixed Apple default mode translation staying inactive while live transcription continued.
- Translation unavailable states now appear in the translation output instead of leaving the pane stuck on `Translating...`.

## 1.2.0 - 2026-05-13

### Added

- Added optional OpenAI Realtime transcription and translation modes for GPT-powered captions.
- Added a realtime translation-only model path with optional translated audio playback.
- Added macOS Keychain storage for user-provided OpenAI API keys.
- Added English, Korean, Japanese, and Simplified Chinese README files.
- Added separate Apple Intelligence Writing Tools buttons for the original and translation panes in the saved transcript editor.
- Added grouped saved transcript display for original-plus-translation saves.

### Changed

- GPT realtime floating captions now show only the current live caption unit instead of the accumulated transcript, so the overlay behaves more like movie subtitles.
- GPT realtime delta handling now builds the current utterance before publishing it to the caption flow.
- GPT modes disable transcript lint cleanup so realtime model output is not rewritten by Apple spell-check cleanup.
- Saved `Original + Translation` transcripts are now stored as separate `*_original.txt` and `*_translation.txt` files that share the same base name.
- The library presents those paired files as one saved transcript and shows original and translation editors in the same detail section.
- The saved transcript editor now uses plain `NSTextView` editors for Writing Tools so macOS treats each pane as editable plain text.
- The library row hit area now spans the full row, making saved transcript selection easier.

### Fixed

- Reduced duplicate source and translation text after paragraph cleanup or settings changes.
- Fixed GPT realtime floating captions so the overlay shows only the current live caption unit instead of the accumulated transcript.

## 1.1.0 - 2026-05-10

### Added

- Added a centered live audio waveform meter that reacts to captured system-audio decibel levels while capture is running.
- Added visible hover, pressed, active, and short click-confirmation feedback to the header transport controls.

### Changed

- Moved the live audio waveform out of the right-side button cluster into a wider center header area.
- Increased audio-level reporting frequency so the waveform responds more smoothly to current input.
- Kept stop, pause/resume, and floating-caption controls grouped on the right while preserving accessibility labels and values.

## 2026-05-09 - Library Modal UI

### Added

- Added a saved transcript content selector for original, original plus translation, or translation-only output.
- Added a confirmation-protected delete-all action for saved transcript files.

### Changed

- Moved saved transcript management out of the sidebar into a focused modal library view.
- Kept the sidebar storage area as a compact entry point for opening saved transcript management.

## 2026-05-09 - Transcript Control and Stability

### Added

- Added a settings control for the silence interval that starts a new transcript paragraph.
- The paragraph break interval keeps the previous default of 5 seconds and can now be adjusted from 1 to 15 seconds in 0.5 second steps.

### Fixed

- Limited live speech analyzer input buffering to the latest 32 audio chunks so delayed analysis cannot grow an unbounded queue.
- Limited the live translation segment cache to 240 recent entries and reset it when the session, language, or model changes.
- Disabled streaming text animation for long transcript updates to reduce SwiftUI layout and attributed-text work during long sessions.
