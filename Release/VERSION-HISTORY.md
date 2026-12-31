# AirTranslate Version History

## 1.33.1 - 2026-12-31

Build **1331** removes the two Microsoft MAI Public Preview transcription models (`MAI-Transcribe-2.5` and `MAI-Transcribe-2-Streaming`, along with `AzureMAIStreamingTranscriber` and Foundry streaming fields) to retain only commercial GA **`MAI-Transcribe-2`** (Azure Speech REST) and **`MAI-Voice-2.1` / `MAI-Voice-2.1-Flash`** (OpenRouter), automatically migrates legacy Preview selections to `MAI-Transcribe-2`, simplifies Azure MAI UI/labels, and bundles the Apache-2.0 (§§7–8) vs. BYOK user responsibility and disclaimer boundary in `THIRD_PARTY_NOTICES.md`, `docs/microsoft-mai-audio.md`, and all four localized READMEs.

## 1.33.0 - 2026-12-31

Build **1330** adds the **Qwen-Audio-4** series (`qwen-audio-4-live`, `qwen-audio-4-asr-streaming`, `qwen-audio-4-asr`, `qwen-audio-4-tts`) using the existing Singapore QwenCloud API key without a workspace ID, adds the **Licenses & Model Terms** section and modal sheet in **Settings > Info** (bundling `THIRD_PARTY_NOTICES.md` inside the app and verifying it in `verify_release_set.py`), clarifies **Microsoft MAI** commercial API vs. personal-only MAI Labs playground boundaries and **EmbeddingGemma 2** Gemma Prohibited Use Policy directly in the UI and documentation, fixes Qwen ASR streaming readiness/transcribe-only/same-language fallback behavior, and updates all four localized READMEs with a clear 3-tier license overview table.

## 1.32.3 - 2026-12-30

Build **1323** fixes [#39](https://github.com/himomohi/AirTranslate/issues/39) so **Check for Updates…** works reliably under VPNs and shared proxy exit IPs (such as Shadowrocket): adds required `User-Agent` and `X-GitHub-Api-Version` headers to the primary GitHub API check, and falls back to the strictly validated `github.com/himomohi/AirTranslate/releases/latest` redirect `Location` header when the API request hits rate limits (403/429) or transient errors.

## 1.32.2 - 2026-12-29

Build **1322** — The DMG pairs the app and Applications folder with a blue waveform arrow. The background includes standard and Retina resolutions. The app and updater code are unchanged from 1.32.1.

## 1.32.1 - 2026-12-29

Build **1321** reuses PCM buffers and assembles 20 ms packets in fixed storage for the optional system-wide audio tap. Three input fields keep their labels visible after typing. Keyboard navigation, selected controls and narrow layouts are clearer in the web documentation. [Model and open source credits](../THIRD_PARTY_NOTICES.md) cover the seven optional downloads, and the app includes the Hy-MT3 license.

## 1.32.0 - 2026-12-27

Build **1320** adds **KoASR Nano 450M** (`DictionLabs/koasr-nano-450m-coreml@756ff2f3`, ~455 MB Core ML `int8` Split Cross-KV conversion of `minpeter/koasr-nano-450m` V5.1.3, Apache-2.0) for local Korean and Korean–English code-switching speech recognition on Apple Silicon, while keeping `v1.31.1`'s vectorized `computeFlat` Mel extraction. It also resolves all five Stitch Loop WCAG 2.2 accessibility insights: `24×24pt` minimum chip delete targets and `8pt` spacing in both `TerminologyChipEditor` and `OpenAISettingsView`, a `@container`-stacked `docs/index.html` engine table with localized inline column labels and ARIA table semantics, dynamic `lang` attributes on both Focus Stage captions, `role="img"` and `aria-hidden="true"` cleanup on the Korean `intro.html` workspace mockup, and a WebVTT description track plus 4-language transcript for the silent docs walkthrough video.

## 1.31.1 - 2026-12-26

Build **1311** fixes a continuous CPU/layout storm while **Settings > Permissions** shows the Screen Recording drag-and-drop guide (`ScreenRecordingDragDropGuideView`, `AppSigningStatus`, `SettingsView`): removes the `0.08 s` `TimelineView` animation loop and `ViewThatFits` wrappers, caches `NSWorkspace` bundle icons, guards `AppBundleDragSourceView.updateNSView` and `NativeBundleDragView.updateTrackingAreas()`, caches `AppSigningStatus.current()` once per process, and skips unchanged `@State` assignments in `refreshPermissionStatuses()`. Live measurement with the guide expanded dropped `ps` CPU from `22.1%` to `0.0%`, `top` CPU from `13.6%` to `0.1%`, threads from `9` to `4`, and `sample` layout-storm frames to `0`.

## 1.31.0 - 2026-12-26

Build **1310** completes all 20 remaining Stitch Loop accessibility, performance, and security improvements, plus a native Finder-identical drag-and-drop Screen Recording permission onboarding guide (`ScreenRecordingDragDropGuideView`), runtime certificate/ad-hoc signing continuity status (`AppSigningStatus`), and `script/signing_identity.sh` + `script/install_local_app.sh` so certificate-signed local updates preserve macOS TCC permissions across version bumps: WCAG 2.2 AA Light Mode contrast tokens, Dynamic Type typography, `.airFocusRing` keyboard navigation, VoiceOver headers/labels, hover-free floating caption controls (`⌘⌥H`, `⌘⌥K`, `⌘⌥B`, persistent Always show overlay controls, `FloatingCaptionPanel` key focus), `docs/index.html` and `intro.html` web accessibility fixes, async startup Keychain checks, cached `DubbingSpeechProgress` bigrams and O(1) eviction, 16-entry `FloatingCaptionLayoutCache`, inactive Cohere buffer skipping, lock-reduced audio callbacks, persistent model manifest caching with bounded 3-way downloads, bounded 4-way multi-segment translation, O(N) `TranscriptTextProcessor.originalIndex`, single-key/coalesced settings persistence, signature-skipped background autosave and async library refresh, Gemini Live `x-goog-api-key` header auth, and Qwen SSRF allowlist with streaming byte cap.

## 1.30.2 - 2026-12-26

Build **1302** applies all five accessibility and performance improvements from the latest Stitch Loop review: non-color OpenAI active rate pills with inline keyword validation feedback and full-width header, pointer-free floating caption repositioning (5 presets, 4-way nudge buttons, `⌘⌥` + Arrow / `⌘⌥0` menu shortcuts), non-color readiness checklist badges (`key.slash.fill` + visible status text), batched provider switches (`<= 1` persist/refresh per switch, `0` on re-selection), and vectorized Accelerate Cohere mel spectrogram extraction (`59.6×–68.4×` faster in local Debug benchmarks).

## 1.30.1 - 2026-12-26

Build **1301** reduces repeated Core Audio output device lookups during translated speech playback (direct `kAudioHardwarePropertyTranslateUIDToDevice` lookup with route reuse across unchanged speaker UIDs, refreshing on device changes, configuration changes, stop, or playback failure) and optimizes Mistral Voxtral realtime partial caption processing (incremental whitespace trimming, decoupled 50 ms partial coalescing with immediate first-partial and final-caption delivery, and duplicate non-final redraw skipping), backed by new regression tests and opt-in streaming benchmarks.

## 1.30.0 - 2026-12-24

Build **1300** fixes [#33](https://github.com/himomohi/AirTranslate/issues/33) (`gpt-live-transcribe` now encodes `"turn_detection": null` with `delay: "low"` and surfaces allowlisted safe server diagnostics while redacting raw `error.message`), adds the **OpenAI Studio** settings panel with **`gpt-transcribe`** (`$0.0045/min`, `Semantic VAD` / `Server VAD`), streaming delay, source-aware noise reduction, prompt & sanitized keyword chips, graceful `session.close` draining, bounded auto-reconnect, `gpt-6-luna` `/v1/responses` defaults, and `tanhf` audio soft limiting.

## 1.29.0 - 2026-12-24

Build **1290** adds local **Hy-MT3 1.8B** and **Hy-MT3 7B** GGUF translation models alongside **Hy-MT2 1.8B**, Azure **MAI-Transcribe-2.5**, Alibaba Cloud **Qwen Audio 3.1 Realtime Flash**, and two new realtime cloud providers: **Soniox (`stt-rt-v6`)** (realtime STT + mid-sentence translation) and **Mistral Voxtral (`voxtral-mini-transcribe-realtime-3-1`)** (sub-500 ms realtime STT). Includes Soniox cross-stream turn-ID pairing, transcribe-only-to-Soniox mode reset, and model-specific Hy-MT missing-model error copy.

## 1.28.1 - 2026-12-23

Build **1281** hardens audio tap lifecycle cleanup (`deinit` teardown and `OSStatus`-guarded route listeners), speaker disconnect fallback via `outputDeviceUID` re-resolution on audio engine configuration changes, atomic visible transcript saving with partial-failure rollback and cancelled-placeholder filtering, and generation-guarded replay cancellation when clearing captions.

## 1.28.0 - 2026-12-23

Build **1280** adds opt-in **System-Wide Audio Tap (Includes Calls)** for FaceTime and iPhone calls on Mac (#30/#31), **Speaker** output device selection across speech outputs (#25/#32), minimalist **Save**, **Clear**, and **Replay** caption board actions (positioned above the scroll viewport with zero overlap), Gemini TTS `steps[].content[]` WAV extraction, Apple untranslated-line recovery, and bounded Gemini Live long-session caption rollover.

## 1.27.4 - 2026-12-12

Build **1274** fixes three Apple Mode failures on macOS (speech authorization callback isolation crash, startup audio backpressure overflow, and false language-pack download prompts after releasing speech assets) and makes updates easier with **AirTranslate > Check for Updates…**, 6-hour automatic re-checks on app activation, and live footer status pills.

## 1.27.3 - 2026-12-12

Build **1273** combines download and restart when idle, keeps download-only available during translation, and avoids duplicate speech permission requests. A change of signing identity on certificate-signed installations requires a choice before replacement.

## 1.27.2 - 2026-12-12

Build **1272** adds **Update and Restart** for future updates. A one-time helper waits for the current app to quit, swaps the verified app into place and opens one copy. If launch fails, it attempts to restore the previous version. Manual installation remains available.

## 1.27.1 - 2026-12-12

Build **1271** adds a Realtime button to Apple Mode, finishes translating confirmed lines when speech continues, keeps floating captions in order during rapid dialogue, improves Korean line breaks and shows new text at full contrast. It fixes the OpenAI realtime translation session request and refines Engine Hub readiness. It adds optional Cohere translation previews, live timing and audio diagnostics, adjustable caption history, and a resizable Saved Transcripts window with source and translation search.

## 1.27.0 - 2026-12-11

Build **1270** refines the workspace UI to a minimalist icon-first layout: collapsing idle readiness tiles into a 3-icon status capsule, trimming quick presets into single-row 1-word pills, replacing ready-state prose with a circular Play trigger, switching header/console toggles and Engine Hub filters/status badges to SF Symbols with tooltips and VoiceOver hints intact, and publishing a Before/After visual comparison card.

## 1.26.0 - 2026-12-11

Build **1260** introduces the A2UI-inspired Focus Stage readiness strip and one-click workflow presets before capture starts, adds a permission-recovery Relaunch button, adds a **Ready** filter tab and price footer in a wider `520pt` Engine Hub popover (pricing checked `2026-12-11`), and refreshes the public landing page (`docs/index.html`) in a Studio Obsidian dark-canvas aesthetic matching the macOS app.

## 1.25.0 - 2026-12-11

Build **1250** updates Gemini Live source transcription to `gemini-transcribe-live-1` with per-turn Verbatim captions and automatic migration from saved `gemini-3.5-transcribe-live` selections, keeping Gemini 4 Live Translate unchanged. It also centralizes provider Keychain queries in `APIKeyStoreCache` and capture pause/resume state in `CaptureControlState`.

## 1.24.0 - 2026-12-08

Build **1240** adds Cohere live caption pacing, with fast previews recommended for Nano and final captions recommended for Full. Cohere live input now has its own automatic detection and 14 language choices, and local files have a separate Clean or Verbatim setting. A preview becomes the final caption in the same line, and only finalized text goes to Apple on-device translation and transcript saving.

## 1.23.0 - 2026-12-08

Build **1230** adds optional on-device Cohere Transcribe 2.0 with two downloadable Core ML models for live captions and local audio file transcription. Live captions can use Apple on-device translation. Cohere model checks continue across repeated settings views, and quitting preserves confirmed captions when transcript saving is enabled. Quitting after stopping a Hy-MT2 session now waits for audio capture and local model cleanup ([#24](https://github.com/himomohi/AirTranslate/issues/24)).

## 1.22.0 - 2026-12-03

Build **1220** upgrades Gemini Live translation to `gemini-4-live-translate` with instant speaker voice replication by default, an optional preset voice selector in Settings > General, and automatic migration from saved `gemini-3.5-live-translate-preview` settings. It also adds Vietnamese source and target language support ([#22](https://github.com/himomohi/AirTranslate/pull/22) by @kwanLeeFrmVi), wraps Saved Transcripts header actions on narrower windows ([#23](https://github.com/himomohi/AirTranslate/pull/23) by @kwanLeeFrmVi), preserves first translations and original row/queue ordering for consecutive short Apple utterances and late corrections, speeds up long-caption tail rendering and revision matching, adds VoiceOver reading on caption cards, and strengthens saved transcript conflict detection, rollback, and temporary demo isolation.

## 1.21.0 - 2026-11-28

### Added

- Local latency trace diagnostics (`AIRTRANSLATE_LATENCY_TRACE=1`) emit opaque `session_id` and `line_id` UUIDs asynchronously without transcript text, and `script/summarize_latency_trace.py` summarizes `first_source_to_translation_ms` for matched `(session_id, line_id)` pairs.
- Added generation-guarded next-utterance audio prefetching in Gemini TTS and MAI Voice speech synthesis.

### Changed

- Overlapped session warmup, speech recognizer startup, and audio capture startup; cached ready Apple Translation sessions per language pair/quality with one-time warmup in both Quality First and Fast Captions modes; preloaded Hy-MT2 during session warmup; and checked Apple Speech installed locales concurrently.
- Tightened Fast Captions recognition cadence and initial short-phrase quiet fallback, skipped idle and finalized-request translation debounce delays, cancelled superseded partial translations when newer utterances arrive, and reused matching completed translations on finalization.
- Replaced `TranslationSegmentCache` with an O(1) LRU cache retained across start/stop (excluding Hy-MT2), added O(1) line ID lookup, coalesced large-transcript preparation off the main actor, and precompiled hot-path text normalization and lint patterns.
- Moved Hy-MT2 model loading, prefill, and token decode onto a dedicated serial queue with cooperative cancellation, FIFO waiters, KV-cache prefix reuse, and coalesced main-actor progress updates.
- Cached Keychain API-key state in memory across all provider stores with atomic `SecItemUpdate` / `SecItemAdd` writes and non-interactive `LAContext` reads.
- Computed input audio levels with Accelerate/`vDSP` without per-callback heap allocations, isolated ScreenCaptureKit `.screen` callbacks, throttled UI audio-meter updates, replaced realtime polling loops with condition waiters, enforced monotonic Qwen/Grok audio pacing, bounded chunked MAI Voice HTTP reads, and split caption board/floating window/audio-meter views to isolate frequent UI invalidations.

### Fixed

- Fixed a startup handshake send-queue race in Gemini Live and Meta Voice realtime sessions.
- Hardened OpenAI translation, Jev transcript selection, and realtime WebSocket sessions with ephemeral `URLSession` configurations and HTTP redirect rejection, synchronized `TranslatedSpeechOutput` utterance state, guarded `GeminiSpeechOutput` player callbacks, and bounded `OpenAIRealtimeTranscriber.stop()` waits.

### Availability

- Requires macOS 26 or later (optional EmbeddingGemma 2 file transcription still requires Apple Silicon and macOS 27 or later).
- DMG and ZIP packages remain ad-hoc signed and unnotarized.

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

- The main window shows the installed version at the bottom left. Open it to see the build number, check GitHub for the latest stable release, or download and open the SHA-256-verified DMG.
- Requires macOS 26 or later. DMG and ZIP packages are ad-hoc signed and unnotarized.

## 1.18.1 - 2026-11-22

### Fixed

- Fixes startup failures when macOS blocks the local translation framework in the signed DMG or ZIP. The release links llama.cpp into the app and omits absolute build-machine source paths. The app features and system requirements are unchanged from 1.18.0.

## 1.18.0 - 2026-11-22

### Added

- Optional local Hy-MT2 1.8B translation: download verified Q4_K_M weights (1.13 GB) in Settings > General to translate Apple Speech captions locally on your Mac with terminology hints, recent caption context, download progress/cancellation, model removal, and a local preview check.
- Adaptive floating-caption backdrop styles (`Frosted Glass`, `Cinema Dark`, and `Transparent`) plus a hover mini-HUD on floating captions (pause/resume, copy latest caption, cycle display mode, resize text `A-`/`A+`, switch backdrop, and close).
- Categorized Engine & Voice Hub popover (`All`, `On-Device`, `Cloud`), interactive Terminology Chip Editor for Apple Translation and Hy-MT2, and Saved Transcripts search, filtering, and Markdown/plain-text export.

### Changed

- Focus Stage single-feed main window with an interactive header language selector/swap, uncollapsed 900pt single-row bottom glass console, timestamped turn cards, isolated `SessionAudioWaveform` updates for lower UI overhead, 2×2 Menu Bar Control Center panel, and streamlined Settings with an API key count badge.

### Fixed

- Hy-MT2 Stop drains pending translations for up to 25 seconds without saving incomplete fragments and clears stale silence status; Azure MAI capture-menu Stop drains final transcripts and excludes provisional drafts; EmbeddingGemma re-checks installed models after live capture and clarifies unreadable audio recovery.

### Availability

- Version 1.18.0 / build 1180 keeps macOS 26 as the minimum OS (`Apple Silicon` and `macOS 27+` remain required only for the experimental EmbeddingGemma file transcription option).
- DMG and ZIP builds remain ad-hoc signed and are not Apple-notarized.

## 1.17.0 - 2026-10-23

### Added

- Optional local English audio-file transcription in Settings > General using the independent public EmbeddingGemma 2 reader v2 reproduction. Requires Apple Silicon and macOS 27+, with a 60-minute / 2 GB input limit. It remains separate from live captions and provides no punctuation, capitalization, translation, or speaker identification.
- The frozen audio encoder and trained reader map time-based audio representations to English words or blank; CTC decoding assembles the transcript. The original experiment's code and reader weights are not public, and its "one hour in about 13 seconds" result is not a performance guarantee for AirTranslate.
- Explicit model download of about 935 MB from a pinned Hugging Face revision, with size and SHA-256 verification, at least 2 GiB free for installation, progress and cancellation. The option uploads neither audio nor results and needs no API key.
- Copy or save the transcript as UTF-8 text and see audio length and processing time for the current run. First model loading and compilation can take longer; cancellation waits for the active model call before discarding its result.

### Availability

- Version 1.17.0 / build 1170 keeps macOS 26 as the app minimum. The existing 1.16.0 caption, transcription, translation, and window-control improvements remain available; they are not new fixes in this release.
- DMG and ZIP remain ad-hoc signed and not Apple-notarized. [Method and setup](../docs/embeddinggemma-transcription.md).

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

- MAI-Transcribe-2-Streaming is a selectable Microsoft Foundry transcription model with intermediate source captions and Apple translation of finalized text. The existing five-second MAI-Transcribe-2 model remains available.
- MAI-Voice-2.1 and MAI-Voice-2.1-Flash are selectable OpenRouter translated-speech models with target-language voice selection and a dedicated Keychain entry.

### Fixed

- Azure capture waits for final translations when stopped, with a bounded timeout, and empty final results clear provisional text from main and floating captions.

## 1.14.2 - 2026-09-24

### Changed

- The main model picker separates realtime translation, realtime transcription, and translated-speech synthesis by provider capability and app workflow. Gemini TTS remains a separate text-translation speech choice.
- Qwen Audio 3.1 Realtime Plus is identified as a full-duplex voice-conversation model that receives AirTranslate translation instructions, not as Qwen3.8's dedicated translation model.

## 1.14.1 - 2026-09-24

### Fixed

- The Gemini model menu now includes Gemini 3.8 Flash TTS and Flash-Lite TTS and saves the translated-speech choice independently from the realtime model.
- Realtime audio continues to use the active provider's native voice; Gemini TTS is used for text-translation workflows.

## 1.14.0 - 2026-09-24

### Added

- The main workspace's bottom-right control now opens a provider and model picker so users can choose the active model without leaving the console.
- Provider-specific model choices are available for Apple, OpenAI, Gemini, Qwen, and Nari, including the current Qwen Audio 3.1, Gemini Live, Gemini TTS, and Nari GA model options where applicable.

### Changed

- The console badge displays the selected model name, and the same popover keeps provider switching, Settings shortcuts, and translated speech model selection together.

## 1.13.0 - 2026-09-24

### Added

- Settings can now choose Apple system speech, Google Gemini 3.8 Flash TTS, or Gemini 3.8 Flash-Lite TTS for translated speech output.

### Changed

- Gemini TTS reuses the Gemini API key stored in macOS Keychain, speaks stable translated segments, and avoids duplicate synthesized speech when realtime audio providers are active.

## 1.12.1 - 2026-09-23

### Fixed

- AirTranslate now launches as a single-instance macOS app, preventing duplicate running copies from the packaged app.

## 1.12.0 - 2026-09-23

### Added

- Qwen LiveTranslate can use `qwen-audio-3.1-realtime-plus` as an alternate realtime model while preserving the existing Qwen3.8 default and saved model choice.
- Settings > General includes Qwen Audio 3.1 ASR Flash Filetrans for asynchronous transcription from a user-provided public HTTPS audio URL. QwenCloud fetches that URL; local audio-file uploads are not supported by this workflow.

### Changed

- Qwen model details explain the Realtime Plus workflow and direct users to the current Singapore console for its usage-based rate.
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

- The floating caption window can now be resized in both width and height.
- Hover states expose clearer drag and resize affordances for the floating caption window.
- Floating captions support a custom font size in addition to the existing preset sizes.
- Floating caption text color, background color, and background opacity can be customized without fading caption text.
- Floating caption window and style preferences persist across launches and can be reset.

## 1.9.0 - 2026-09-16

### Added

- Optional Nari STT sends microphone or Mac audio to Nari Qwen3-ASR for realtime source transcription after the user configures a Nari API key.
- Nari model selection includes the current GA STT IDs `qwen3-asr-fast` and `qwen3-asr`; model availability, limits, and paid-credit requirements follow Nari's current provider documentation and account state.
- Nari can use manual source language selection or Nari-specific automatic spoken-language detection for supported spoken languages, including Korean.

### Changed

- API key settings now use one provider list for OpenAI, Gemini, Meta, Azure, and Nari, with saved/setup state, active engine context, provider icons, key-console links, and a Keychain information popover.
- Nari STT starts as original-only transcription by default, then can use Apple Translation when translation output is enabled and the source language is available.
- New Nari selections use the GA Fast model with a paid-credit notice. Saved Free Public Beta model choices are preserved and blocked from starting, without automatic migration to a paid model; users can explicitly select a GA model in Settings > General to resume.
- Localized README files now describe the current product surface and point release chronology to `CHANGELOG.md` and this version history.
- Public release metadata and README download links are updated for 1.9.0/build190.

### Fixed

- Nari API key presence checks avoid reading secret values or triggering Keychain authentication UI during startup status checks.
- Nari session lifecycle handling preserves completed captions across pause, stop, reconnect, and queue-limit failures while avoiding replay of unfinished audio.
- README provider copy now makes clear that configured keys are not proof of external provider authorization.

## 1.8.0 - 2026-09-08

### Added

- Azure MAI preview mode sends 5-second audio chunks to Azure Speech MAI-Transcribe-2 with a user-provided Azure Speech endpoint and API key, then translates captions through Apple Translation.
- Apple caption pipeline coverage now includes segment metadata, repeated final utterances, stale recognition rejection, bounded partial translation requests, and Stage rewrite presentation.

### Changed

- Transcript file saving is opt-in. Stop and app quit do not write `.txt` files unless **Save Transcript Files** is enabled in Settings > Transcript.
- Apple Mode now preserves audio segment identity and final-result revisions through recognition, translation, display, and saved transcript staging.
- Stage caption rewrites wait briefly before replacing readable text, while first text and appended text still appear immediately. Floating-caption stale translation expiry is calculated from the request deadline.

### Fixed

- Short final utterances and repeated sentences are preserved instead of being collapsed into nearby partial or final results.
- Transcript pane copy buttons remain discoverable through keyboard and accessibility focus.

## 1.7.1 - 2026-09-02

### Added

- Caption Stability (Responsive / Balanced / Steady) and Caption Alignment (Center / Left) in Settings and the menu bar.

### Changed

- Floating captions reserve a fixed caption height and fade replacements in one piece so the source line does not jump.

### Fixed

- Floating translations hold the previous translation until a replacement is ready, instead of rewriting or flickering on every recognizer revision.

## 1.7.0 - 2026-09-02

### Added

- Optional Meta Scribe mode powered by Muse Voice Transcribe adds realtime transcription, speaker labels, and 25-language code-switching before AirTranslate's existing translation layer. A user-provided Meta API key is required; Apple Mode remains the local-first default.

### Changed

- The main window is now a Stage & Console layout: live captions fill the window as turn-based blocks, and a floating console bar holds Start/Stop, audio source, language route, output mode, voice output, and the active engine. The settings sidebar is gone.
- A shared Air teal design system covers listening/paused/stopped colors, layered surfaces, and caption typography across the main window, Settings, transcript library, floating captions, and menu bar.
- Custom controls use an accent-colored focus ring, Start receives initial focus, and session-locked controls stay dimmed with a single lock indicator.

### Fixed

- Apple Mode no longer accumulates the entire session into one caption line. It rolls the live line into a new turn block after roughly 600 committed characters or a long silence, and late final results that revise a rolled sentence merge instead of duplicating. Saved transcripts still contain the full session.
- The Stage no longer goes blank after a long session or a stop/start cycle. The feed renders the 12 most recent turn blocks with a plain stack so rendering cost stays constant.

## 1.6.2 - 2026-08-27

### Fixed

- AirTranslate requests Screen Recording access only on the first necessary attempt; later failures show the existing macOS Privacy & Security recovery path without reopening the system request.
- Permission guidance now tells users to keep only the intended AirTranslate installation because older or differently signed copies with the same bundle identifier can create conflicting TCC identities.
- Public DMG and ZIP artifacts remain ad-hoc signed, so TCC permission inheritance is not guaranteed between updates and the newly installed build may need to be confirmed in System Settings.
- The hidden Settings Scene no longer participates in capture-start segmented-control state changes, preventing its disabled `Picker` from entering an AppKit focus-navigation/AttributeGraph CPU loop and allowing the top Gemini Live Start flow to proceed.

## 1.6.1 - 2026-08-27

### Fixed

- The top Start control now begins Gemini Live capture with the selected Gemini mode.
- Segmented capture controls no longer use AppKit's dynamic disabled state during startup, avoiding its focus-navigation/AttributeGraph CPU loop while retaining the visible locked state.
- Start failures now remain in the main window with an appropriate API-key Settings, macOS Privacy Settings, or retry action instead of disappearing as a transient overlay.
- Local launch verification checks the exact executable inside the current `dist/AirTranslate.app`, so an older same-bundle-ID copy cannot be reported as the active build.
- Permission guidance identifies the current signed AirTranslate build and asks for one targeted Settings refresh only when macOS does not recognize it; routine TCC resets are not required.

## 1.6.0 - 2026-08-27

### Added

- Optional Gemini 3.5 Transcribe Live for original-only captions with automatic spoken-language detection when the user supplies a Gemini API key.

### Changed

- Gemini Live now handles finished session state, scheduled session resumption, GoAway reconnection recommendations, bounded context compression, and 40 ms audio transmission for more resilient long-running capture.
- The workspace and Settings reflow at the minimum window size without hiding controls, and Apple, GPT, and Gemini transcription modes share the same original-only output behavior.

### Fixed

- Original-only transcription no longer leaves translated-voice controls or target-language routing visible.

## 1.5.1 - 2026-08-09

### Added

- Per-permission rows with available status or System Settings verification guidance, refreshable permission state, translation-asset download progress/error/retry feedback, and visible app version/build details.

### Changed

- The workspace, sidebar, menu bar, floating captions, transcript library, and Settings now share a minimal design system with consistent spacing, icon sizing, surfaces, selection, and hover feedback.
- Settings communicate API-key replacement, active control dependencies, caption-preview behavior, keyboard navigation, accessibility values, and Reduce Motion behavior more clearly.

### Fixed

- Voice volume is no longer interactive while translated voice output is unavailable or off.
- API-key persistence uses one session-store path instead of duplicate Settings-level Keychain writes.
- Startup API-key presence checks no longer read secret data or allow authentication UI before the first window appears.
- The About pane resolves version/build metadata from the packaged executable that is actually running.
- Failed translation-language assets can be retried, and each Settings section retains a stable scroll identity.

## 1.5.0 - 2026-08-02

### Added

- Added optional GPT Transcription with `gpt-live-transcribe` for source-only live captions when the user provides an OpenAI API key. Apple Mode remains the default local-first path.
- Added lifecycle regression tests for permission cancellation, stale callbacks, external system-audio stops, restart behavior, configuration locking, and explicit speech-input backpressure handling.

### Changed

- Apple Mode start attempts now use generation-scoped ownership so an old permission, warm-up, or callback cannot mutate a newer capture session.

### Fixed

- An external system-audio user stop now saves the active transcript, unlocks the session, and allows the next start to proceed normally.
- Speech-input backpressure is surfaced as a controlled stop instead of silently losing audio.
- Stale OpenAI and Gemini connection errors can no longer replace the current session state or expose raw provider connection details in the UI.

## 1.4.2 - 2026-07-31

### Fixed

- Release and local app signatures now embed the required microphone audio-input entitlement while retaining Hardened Runtime.
- The privacy-reset helper now resets Microphone permission, and packaging checks verify the release/debug entitlement separation before distribution.

## 1.4.1 - 2026-07-24

### Changed

- Apple-mode translated speech now waits for stable sentence boundaries during streaming and speaks final unpunctuated translations immediately when the request completes.
- Dubbing speech progress is isolated in AirTranslateCore with focused regression coverage for streaming rewrites, finalization revisions, suffix replays, priming, and repeat expiry.

### Fixed

- Prevented translated speech from repeating the tail of a restored sentence after a shorter streaming rewrite.
- Suppressed near-duplicate finalization variants and text that was already visible before dubbing was enabled.
- Prevented short suffix replays while keeping legitimate later repeated phrases speakable.

## 1.4.0 - 2026-07-10

### Added

- Periodic transcript checkpoints during active capture and native macOS capture shortcuts.
- Regression tests for long-session responsiveness, realtime provider tails, retry policies, floating-window visibility, and speech backlog limits.

### Changed

- Apple basic mode now bounds long-session MainActor work with automatic update coalescing, background translation preparation, and a bounded LRU cache.
- Gemini Live uses explicit activity detection and bounded pre-setup audio buffering.
- OpenAI translation streams partial results and applies bounded retry and timeout behavior.
- Workspace, sidebar, menu bar, floating-caption, and settings interactions have clearer state, keyboard, accessibility, and reduced-motion behavior.

### Fixed

- Preserved the final buffered words across realtime completion, pause, stop, and termination paths.
- Prevented translated speech and realtime audio queues from accumulating unbounded stale output.
- Restored off-screen floating caption windows to a visible display.
- Redacted authenticated Gemini WebSocket details from network errors shown to users.

## 1.3.6 - 2026-06-13

### Added

- Gemini 3.5 Live Translate mode for direct audio-to-live-translation sessions.
- Gemini API key storage in macOS Keychain.
- Compact LIVE Translation control for API-backed GPT and Gemini modes.
- Sidebar voice-output toggle and translated-voice volume slider.

### Changed

- GPT mode now uses OpenAI Realtime Translation for the live translation path and shows source transcript updates.
- API-backed modes now use one translated-audio output path and default voice output on.
- Apple basic mode defaults voice output off while allowing manual translated speech output.
- Settings and sidebar controls now separate Apple, GPT Realtime, and Gemini Live modes more clearly.

### Fixed

- Source-language quick changes no longer switch translation sessions to Transcribe Only mode.
- GPT realtime translation now shows the original transcript.
- GPT and Gemini live translated audio playback now uses the translated voice path consistently.
- Apple basic-mode translated speech no longer lowers the Mac system volume.

## 1.3.5 - 2026-06-13

### Changed

- Saved transcript history now loads lightweight previews first and opens full text only when a transcript is selected.
- Realtime GPT transcript updates are coalesced to reduce MainActor and UI churn during long sessions.
- Realtime audio send backlog is bounded so stalled network sends cannot accumulate without limit.
- Start/stop capture teardown is serialized before a new capture start.

### Fixed

- Very large transcript panes now render a bounded display tail even in standard session mode while preserving the full saved text.

## 1.3.4 - 2026-05-26

### Changed

- Floating caption wrapping now scales with the selected text size so larger captions keep readable text within the floating window.

## 1.3.3 - 2026-05-26

### Added

- Added a dedicated Transcribe Only output mode that shows only the original transcript pane.

### Changed

- Floating captions keep the wrapping improvements from 1.3.2-era development and stay original-only during Transcribe Only sessions.
- Transcribe Only language changes now keep the hidden target language aligned with the visible source language.

### Fixed

- Prevented blank translation-only floating captions while Transcribe Only mode is active.

## 1.3.2 - 2026-05-17

### Fixed

- Centered the empty transcript placeholder in the main workspace.

## 1.3.1 - 2026-05-16

### Changed

- Temporarily disabled Apple basic-mode source language auto-detection while language-switch handling is improved.
- Added a clear in-app notice when the disabled auto-detect toggle is clicked.

### Fixed

- Prevented saved auto-detect preferences from re-enabling the feature in this build.

## 1.3.0 - 2026-05-16

### Added

- Added input support for built-in, Bluetooth, and AirPods microphones.
- Added source language auto-detection for Apple basic mode when language inference is available.

### Changed

- Improved microphone pipeline stability for long sessions.

### Fixed

- Fixed duplicate transcript input from unstable microphone transitions.
- Reduced duplicate segments when switching capture source setup.

## 1.2.1 - 2026-05-14

### Changed

- Apple mode now keeps the visible mode and internal translation state aligned.
- GPT mode setup now uses the same session-level mode switching path as Apple mode.

### Fixed

- Fixed Apple default mode translation staying inactive while transcription continued.
- Translation unavailable states now show a clear message in the translation output.

## 1.2.0 - 2026-05-13

### Added

- Optional GPT realtime transcription and translation modes.
- Realtime translation-only path with optional translated audio playback.
- macOS Keychain storage for user-provided OpenAI API keys.
- English, Korean, Japanese, and Simplified Chinese README files.

### Changed

- GPT realtime floating captions show only the current live caption unit instead of the accumulated transcript.
- GPT realtime output is preserved without transcript lint cleanup rewriting model text.
- Saved original-plus-translation transcripts are grouped as one library item.

### Fixed

- Reduced duplicate live transcript text after paragraph cleanup or settings changes.
- Improved per-pane editing behavior for saved original and translated transcripts.

## 1.1.0 - 2026-05-10

### Added

- Centered live audio waveform meter.

### Changed

- Improved hover, pressed, active, and click-confirmation feedback for transport controls.
- Moved the live audio waveform into the center header area.

## 2026-05-09 - Library Modal UI

### Added

- Original-plus-translation saved transcripts grouped into a single library row.
- Confirmation-protected delete-all action.

### Changed

- Saved transcript management moved from the sidebar into a focused modal.

## 2026-05-09 - Transcript Control and Stability

### Added

- Configurable silence interval for paragraph breaks.

### Fixed

- Bounded speech analyzer input buffering.
- Bounded translation segment cache.
- Reduced text animation work for long transcript updates.
