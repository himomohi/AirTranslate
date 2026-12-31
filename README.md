<p align="center">
  <img src="docs/assets/airtranslate-readme-hero.png" alt="AirTranslate" width="720">
</p>

# AirTranslate

<p align="center">
  <a href="https://buymeacoffee.com/himomohi1"><img src="https://img.shields.io/badge/Buy%20Me%20a%20Coffee-Support%20AirTranslate-FFDD00?style=for-the-badge&logo=buymeacoffee&logoColor=000000" alt="Buy Me a Coffee — Support AirTranslate"></a>
</p>

Live Mac audio captions and translation for meetings, videos, lectures, interviews, and streams.

<p align="center">
  <a href="https://github.com/himomohi/AirTranslate/releases/latest/download/AirTranslate.dmg"><img alt="Download AirTranslate.dmg" src="https://img.shields.io/badge/Download-AirTranslate.dmg-2EA44F?style=for-the-badge&logo=apple&logoColor=white"></a>
  <a href="https://github.com/himomohi/AirTranslate/releases/latest"><img alt="Latest public release" src="https://img.shields.io/github/v/release/himomohi/AirTranslate?style=for-the-badge&label=Latest"></a>
  <a href="LICENSE"><img alt="License: Apache 2.0" src="https://img.shields.io/badge/License-Apache%202.0-blue?style=for-the-badge"></a>
</p>

<p align="center">
  English ·
  <a href="README.ko.md">한국어</a> ·
  <a href="README.ja.md">日本語</a> ·
  <a href="README.zh-CN.md">中文</a> ·
  <a href="CHANGELOG.md">Changelog</a> ·
  <a href="docs/GETTING-STARTED.md">Getting Started</a> ·
  <a href="THIRD_PARTY_NOTICES.md">Models and licenses</a>
</p>

AirTranslate captures audio playing on your Mac, transcribes it live, translates it when you choose a translation workflow, and can keep captions floating above other apps. Apple Mode remains the default local-first workflow. Cloud engines are optional and become available after you configure the matching provider key.

## Download

Latest release **v1.33.0** · [Watch the demo video](https://github.com/himomohi/AirTranslate/blob/master/docs/assets/airtranslate-readme-demo.mp4)

> Adds the **Qwen-Audio-4** model series (`qwen-audio-4-live`, `qwen-audio-4-asr-streaming`, `qwen-audio-4-asr`, `qwen-audio-4-tts`) using your Singapore QwenCloud API key (no workspace ID required), adds a full **Licenses & Model Terms** section and sheet inside Settings > Info (bundling `THIRD_PARTY_NOTICES.md`), clarifies **Microsoft MAI** commercial API vs. personal-only MAI Labs playground boundaries and **EmbeddingGemma 2** policy requirements, fixes Qwen ASR streaming readiness/transcribe-only edge cases, and upgrades the License overview tables across all four READMEs.

- [Download AirTranslate.dmg](https://github.com/himomohi/AirTranslate/releases/latest/download/AirTranslate.dmg)
- [Download AirTranslate-1.33.0.zip](https://github.com/himomohi/AirTranslate/releases/download/v1.33.0/AirTranslate-1.33.0.zip)
- [Download AirTranslate.dmg.sha256](https://github.com/himomohi/AirTranslate/releases/latest/download/AirTranslate.dmg.sha256)
- [AirTranslate 1.33.0 release notes](https://github.com/himomohi/AirTranslate/releases/tag/v1.33.0)
- [View release history](Release/VERSION-HISTORY.md)

The open-source DMG and ZIP are ad-hoc signed and not Apple-notarized. If macOS blocks the first launch, follow the [installation guide](docs/GETTING-STARTED.md). Check the DMG hash with:

```bash
shasum -a 256 AirTranslate.dmg
cat AirTranslate.dmg.sha256
```

## Accessibility and maintenance roadmap

When a lecturer pauses, viewers still need time to finish reading the translation. I am the primary maintainer of AirTranslate, an Apache-2.0 macOS app that captions and translates system audio in a floating overlay, even when the source app has no captions in the viewer's language. The default Apple workflow needs no third-party API key.

Public reports guide the work. A user reported that FaceTime and iPhone calls answered on the Mac produced no captions (#30), and v1.28.0 added an opt-in system-wide audio tap, off by default. Another user found that OpenAI rejected AirTranslate's realtime session settings (#29, #33). Both were fixed, and #33 was closed about 9 hours after it was filed, in v1.30.0 on 2026-12-24. As of 2026-12-25, the repository has 508 stars and 60 forks, 229 commits on master (215 by me), 54 changelog versions since May 2026, and 15 versions in the last 30 days. All 13 issues are closed, and 14 people outside the project have opened issues or pull requests.

With Codex for Open Source support, I would focus on reliability and security rather than more features:

1. Turn public bug reports into at least 12 reproducible regression tests for caption pauses, overlapping corrections, audio startup, call capture, and OpenAI realtime session setup.
2. Replay 40 synthetic clips in English-to-Korean and Korean-to-English, and publish how often translations are missing and how long the first translation takes, compared with the current release on the same Mac.
3. Use Codex Security to review the parts that touch sensitive data: Keychain storage for 11 provider credentials, the direct WebSocket and HTTPS connections to each provider, the opt-in call-audio tap, transcript files, and the self-update path that downloads and replaces the app. I would publish a SECURITY.md with a private reporting route and fix confirmed findings with regression tests.
4. Use API credits to run real OpenAI Realtime sessions (gpt-realtime-translate, gpt-live-transcribe, gpt-transcribe) in an automated compatibility suite, so protocol changes like #29 and #33 are caught before users report them, and to run Codex-based review of incoming issues and pull requests.

## App updates

Choose **AirTranslate > Check for Updates…** from the menu bar or select the version badge at the bottom left. AirTranslate also re-checks automatically every 6 hours when you return to an idle window and shows live status pills (**Update available**, **Downloading…**, **Restart ready**). When translation is stopped and there are no captions to review, choose **Update and Restart**. AirTranslate downloads the official DMG, checks its size and SHA-256, replaces the app after it quits and opens one copy. Choose **Download Only** to keep working. If a session starts or captions arrive during download, the app waits for you to restart.

macOS may ask for permission again after an update. If the signing identity of a certificate-signed app changes, you can keep the installed version or confirm the change for this update.

If the restart button is missing or the app is in a read-only location, choose **Open Installer**. Quit AirTranslate and drag the new app into Applications.

## Real App

| Minimalist Focus Stage & Console | Single-Row Engine Hub |
| :---: | :---: |
| ![AirTranslate minimalist workspace](docs/assets/airtranslate-workspace.jpg) | ![AirTranslate Engine Hub](docs/assets/airtranslate-engine-hub.png) |

AirTranslate keeps the source transcript and translated text in one workspace, with hover tooltips and VoiceOver labels on every icon control plus a floating caption option for watching or listening in another app.

### Interface at a Glance

| Control | Meaning |
| --- | --- |
| Version & update pill | Open via **AirTranslate > Check for Updates…** or bottom-left pill to check, download, or restart when ready. |
| Apple caption mode `∿ / ✨ / ⚡` | Choose the waveform for **Realtime**, the default. Fast Captions uses shorter speech context. Quality first is available on macOS 26.4 and later. Changes during capture apply to the next session. |
| Readiness status capsule | Live permission, active engine (`key.slash.fill` when missing), and floating caption status with non-color glyphs and text labels (click to configure or toggle) |
| Preset dock (`Apple · Cohere · Gemini 4 · Transcribe`) | Single-row one-click workflow switch |
| Bottom console (`▶`, `🔊 / 🎤`, `💬 / 〰`) | Start/stop (`⌘↩`), audio source (`Mac Audio / Microphone`), and output (`Translation / Transcribe Only`) |
| Engine Hub (`⊞ · ✓ · 🖥 · ☁️`) | **Ready** checks installed models, language support and provider settings. Use the status icon for details or `🔑` to configure a key. Pricing is shown per minute. |
| Status icon | See time to the first caption and translation, including previews, and the first local queue wait. A dash means no measurement. |
| Caption board (`↓ · 🗑 · 🔊`) | Save visible captions to transcripts, clear the screen (keeping saved files), or replay finalized translations. |
| Settings → Audio | Optional **System-Wide Audio Tap (Includes Calls)** (off by default) captures FaceTime and iPhone calls answered on this Mac, excluding AirTranslate’s own sound. |
| Settings → Output | Choose a **Speaker** output device for translated speech, with automatic fallback when disconnected. |
| Settings → Permissions | Drag AirTranslate directly into System Settings using the interactive guide (or Show in Finder), inspect certificate vs ad-hoc signing persistence across updates, and check whether audio is arriving. |
| Settings → Transcript | Show 12 turns per page by default, 30, 60 or all. Browse earlier turns and jump back to live captions. |
| Library | Resize the window or stack editors by narrowing it. Enable **Include text** to search saved source and translated text, then use ⌘G in the selected record. |
| Floating captions | For a film, choose **Translation** for translated dialogue alone or **Original + Translation** for both languages. **Balanced** keeps the current line visible while you wait. In Apple Realtime, two short replies can stay above the next line when there’s room. |

## Start In 3 Steps

1. Install the app, launch the exact copy you want to use, and click the center permission trigger (or **Relaunch** after granting Screen & System Audio Recording).
2. Check the 3-icon readiness capsule, select your language pair, and pick Apple Mode or an engine preset from the Focus Stage or Engine Hub.
3. Click **Start** (`▶` / `⌘↩`), play Mac audio or choose the microphone icon (`🎤`), and read captions in the workspace or floating caption window.

API-backed engines become available after you configure their keys in **Settings > API Keys**. A configured key means AirTranslate has local provider settings; provider access is checked when a session starts.

## Core Features

- System-audio capture through ScreenCaptureKit, plus built-in, Bluetooth, and AirPods microphone input.
- Apple Mode uses Apple Speech and Apple Translation. Select **Realtime**, **Quality first** or **Fast Captions** in the main window.
- Optional local **Hy-MT3 1.8B**, **Hy-MT3 7B**, and **Hy-MT2 1.8B** translation (`Settings > General` model download) using Apple Speech and the bundled `llama.cpp` runtime with no API key.
- Original-only transcription for source captions without translation.
- Floating captions, saved transcript library, optional translated speech, and one-click language swap.
- VoiceOver reads the original and translated text on each caption card.
- Adaptive floating captions with three backdrops (`Frosted Glass`, `Cinema Dark`, and `Transparent`), a hover mini-HUD, five text styles, font and color options, width, line spacing, ordering, previews, persistence, and reset in Settings.
- Transcript file saving is off by default; enable **Save Transcript Files** when you want plain `.txt` files in Application Support.
- Four app languages: English, Korean, Japanese, and Simplified Chinese.
- Minimalist icon-first Focus Stage with a compact readiness status capsule (distinct status glyphs + text labels, including `key.slash.fill` when a cloud API key is missing), permission-recovery **Relaunch**, single-row workflow presets (`Apple`, `Cohere`, `Gemini 4`, `Transcribe`), SF Symbol header/console controls, and a single-row Engine Hub with **Ready** icon filter and per-minute pricing summaries.

## Engines

| Engine | Role | Requires |
| --- | --- | --- |
| Apple Mode | Local transcription and translation with Realtime selected by default. Choose your source language manually. Automatic source language detection is currently disabled in Apple Mode. | None |
| Cohere Transcribe 2.0 (Local) | Transcribes live audio and local files in 14 languages, including the Korean and Korean–English fine-tune **KoASR Nano 450M**. Choose automatic live input detection or set the language manually. Choose Fast Captions or Final Captions Only and set Clean or Verbatim separately for files. Live captions can use Apple on-device translation. With a fixed input language and fast captions, **Translation preview** can translate stable words early. It starts off. Only confirmed translations are saved or spoken. | Download a model in Settings > General (no API key). [Model and file guide](docs/cohere-transcribe-2.md) |
| Hy-MT (Local) | Local on-device translation for Apple Speech captions via the bundled `llama.cpp` runtime (**Hy-MT3 1.8B / 7B** and **Hy-MT2 1.8B**). | Opt-in model download in Settings > General (no API key). [Local translation guide](docs/hymt-local-translation.md) |
| OpenAI Audio | Choose realtime translation (`gpt-realtime-translate`), streaming transcription (`gpt-live-transcribe`), or committed-turn transcription (`gpt-transcribe` with Semantic/Server VAD). Supports source-aware noise reduction, streaming delay, multi-language auto-detect, topic prompt, sanitized keywords, and allowlisted setup diagnostics without exposing raw server messages. | OpenAI. [OpenAI Realtime guide](docs/openai-realtime.md) |
| Gemini Live | Realtime speech translation with Gemini 4 Live Translate (instant voice replication by default or optional preset voice in Settings) or source-only transcription with automatic spoken-language detection. Source-only transcription uses `gemini-transcribe-live-1` and requires a user-provided Gemini API key. | Gemini |
| Meta Scribe | Speaker-labeled multilingual transcription before AirTranslate translation. | Meta |
| Azure MAI | MAI-Transcribe-2 or **MAI-Transcribe-2.5** (Public Preview, 65 languages) via five-second REST chunks, or MAI-Transcribe-2-Streaming with partial captions and Apple translation. | Resource key and endpoint; Foundry deployment name for streaming |
| Nari STT | Nari Qwen3-ASR source transcription from microphone or Mac audio. | Nari |
| Grok STT | Grok Voice Transcribe 2.0 source transcription from microphone or Mac audio. | SpaceXAI (xAI) |
| Qwen LiveTranslate | Qwen3.8 is the dedicated realtime translation model. **Qwen Audio 4 Live** and Qwen Audio 3.1 Realtime Plus/Flash are full-duplex voice-conversation models used with translation instructions. **Qwen Audio 4 ASR Streaming** provides 153-language streaming STT paired with Apple Translation. | Alibaba Cloud Singapore API key; workspace ID for Qwen3.8 only |
| Soniox | Realtime transcription and mid-sentence one-way translation with **`stt-rt-v6`** across 60+ languages. | Soniox |
| Mistral Voxtral | Sub-500 ms realtime source transcription with **`voxtral-mini-transcribe-realtime-3-1`** (Public Preview, 46 languages), paired with Apple or Hy-MT translation. | Mistral AI |

Qwen Audio File Transcription in Settings > General supports **Qwen Audio 4 ASR** (synchronous, up to 5 min, 153 languages) and Qwen Audio 3.1 ASR Flash Filetrans (asynchronous, up to 12 hr / 2 GB) from a public HTTPS audio URL. **Qwen Audio 4 TTS** (138 languages) is available in the translated speech output picker. QwenCloud fetches the URL; local audio-file uploads are not supported by this workflow.

Grok STT is available. It starts with original-only captions and uses your own xAI API key. See [Grok STT notes](docs/grok-stt.md) for setup, language behavior, and verification limits.

Nari STT is optional. The first Nari selection starts as original-only transcription; translation uses Apple Translation when the source language is available. Nari's current GA STT model IDs are qwen3-asr-fast and qwen3-asr; availability, rate limits, and paid credits follow Nari's provider documentation and account state, summarized in [docs/nari-stt.md](docs/nari-stt.md).

Nari supports manual source-language selection and automatic spoken-language detection, including Korean.

New Nari selections use the GA Fast model and require Nari credits. Saved Free Public Beta model choices are preserved and blocked from starting; they are never automatically upgraded to a paid model. Review the billing notice in Settings > General and explicitly select a GA model to resume Nari STT.

## Floating Captions

Floating captions display the original and/or translated text over your content with selectable **Frosted Glass** (default), **Cinema Dark**, or **Transparent** backdrops, and keep the overlay invisible when no caption text is present. Hovering over visible captions—or pressing `⌘⌥H` / enabling **Always show overlay controls**—reveals a keyboard-focusable mini-HUD for pause/resume, copying the latest caption (`⌘⌥K`), cycling display mode, `A-`/`A+` text sizing, switching backdrop (`⌘⌥B`), and closing. Caption controls remain in Settings, the main window, and the menu bar, including pointer-free positioning (5 screen presets, 4-way nudge buttons, `⌘⌥` + Arrow keys, and `⌘⌥0` reset) and ⌘⇧C to show or hide captions.

Choose from five text styles (Everyday, Cinema, Lecture, High contrast, and Light scene), four font families, weight, line spacing, shadow or outline, text color, alignment, line count, and translation-first ordering. The preview uses the actual 18–72 pt text size over a light or dark sample scene. Preview sample captions without recording, and adjust their width and always-on-top behavior in Settings. Existing appearance preferences still load and preserve your chosen style and backdrop.

## Microsoft MAI audio

Choose **MAI-Transcribe-2-Streaming** under Azure MAI for partial source captions. Configure the Microsoft Foundry resource endpoint (`https://<resource>.services.ai.azure.com`), its key and your deployment name in API Keys. AirTranslate commits audio every three seconds and at pause/stop, then translates finalized text with Apple. The five-second REST **MAI-Transcribe-2** and **MAI-Transcribe-2.5** (Public Preview, 65 languages) options remain available.

Choose **MAI-Voice-2.1** or **MAI-Voice-2.1-Flash** in translated speech output and save an **OpenRouter** key. Voice selection follows the target language and the published voice catalog. Korean is supported; Japanese currently is not. Only translated text is sent for voice generation. Provider usage is billed separately. [Configuration details](docs/microsoft-mai-audio.md).

Microsoft MAI models are proprietary closed-weight cloud APIs accessed with your own Azure Speech / Microsoft Foundry or OpenRouter credentials (not the personal-only MAI Labs web playground). Public Preview models (`MAI-Transcribe-2.5`, `MAI-Transcribe-2-Streaming`) carry no SLA under Microsoft Azure Preview Terms. See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) for full model licenses and terms.

Stopping Azure capture waits for the last finalized translations within a bounded timeout. Empty final Azure results clear provisional text from both the main workspace and floating captions.

## API Keys

The API Keys screen manages **OpenAI**, **Gemini**, **Meta**, **Azure**, **Nari**, **SpaceXAI (xAI)** · **Alibaba Cloud (Qwen)** · **Soniox** · **Mistral AI** · **OpenRouter** · **TypeSafe (Jev)** in one provider list. Rows show configured/setup state, provider icons, key console links, and an information popover explaining that configured keys do not prove provider authorization.

Keys are stored in macOS Keychain. AirTranslate does not ship with an account system, a developer-operated relay server, or hardcoded provider keys.

The Gemini key is shared by Gemini Live and optional Gemini translated speech output. Selecting Gemini TTS does not verify account authorization, billing, quality, or latency until used with a real account.

## Privacy

- Apple Mode uses macOS frameworks and locally managed Apple language assets.
- Cohere downloads model files only on request. Audio and transcript text stay on the Mac.
- EmbeddingGemma 2 file transcription downloads models only on request and processes audio and transcripts locally without uploading them.
- GPT, Gemini, Meta, Azure, Nari, Grok, Qwen, Soniox, and Mistral modes send only the audio or text needed for the selected feature directly to that provider using your key. Gemini TTS sends stable translated text only after you choose a Gemini speech model.
- Saved transcripts are normal text files on your Mac only when file saving is enabled.
- Search the library by title to edit a record or export it as Markdown or plain text. If a file changes in another app while you edit, AirTranslate keeps your draft. Copy your edits before reselecting the record to load the updated file.
- See [Release/PRIVACY-NOTICE.md](Release/PRIVACY-NOTICE.md) for the longer provider and storage guide.

## Requirements

- macOS 26.0 or later
- Optional EmbeddingGemma 2 file transcription: Apple Silicon and macOS 27 or later
- Swift 6.4 or later for source builds
- A Mac that supports system-audio capture
- Apple Speech and Apple Translation framework availability
- Optional provider keys for OpenAI, Gemini, Meta, Azure Speech, Nari, xAI, Alibaba Cloud, Soniox, or Mistral AI

## Documentation

- [Getting Started](docs/GETTING-STARTED.md)
- [Development](docs/DEVELOPMENT.md)
- [OpenAI Realtime guide](docs/openai-realtime.md)
- [Hy-MT local translation (Hy-MT3 1.8B / 7B, Hy-MT2 1.8B)](docs/hymt-local-translation.md)
- [Soniox realtime STT and translation](docs/soniox-stt-translation.md)
- [Mistral Voxtral realtime STT](docs/mistral-voxtral-stt.md)
- [Nari STT notes](docs/nari-stt.md)
- [EmbeddingGemma 2 method and file transcription](docs/embeddinggemma-transcription.md)
- [Changelog](CHANGELOG.md)
- [Version History](Release/VERSION-HISTORY.md)

<details>
<summary>Build from source</summary>

```bash
./script/build_and_run.sh
./script/build_and_run.sh --verify
swift test
```

More commands are in [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md).

</details>

## Contributing

Keep user-facing release chronology in [CHANGELOG.md](CHANGELOG.md). README files should describe the current product, download path, and provider boundaries instead of repeating every past release note.

## License

AirTranslate is released under the [Apache License 2.0](LICENSE). Copyright attribution is provided in [NOTICE](NOTICE).

| Category | Models / Components | License & Terms |
| --- | --- | --- |
| **App & bundled OSS** | AirTranslate, `llama.cpp` b12317, adapted `FluidAudio` / `eg2-transcribe` | Apache-2.0 / MIT (included in `Contents/Resources/ThirdParty`) |
| **Optional on-device downloads** | `Hy-MT2/3`, `Cohere Transcribe 2.0`, `KoASR Nano 450M` (commercial-safe), `EmbeddingGemma 2` | Apache-2.0 (+ Google [Gemma Prohibited Use Policy](https://ai.google.dev/gemma/prohibited_use_policy) for EmbeddingGemma 2); downloaded on request, never bundled |
| **Optional cloud APIs (BYOK)** | **Microsoft MAI** (Azure Speech / Foundry / OpenRouter — **not** personal-only MAI Labs playground; Preview has no SLA), OpenAI, Google Gemini, Meta, Nari, xAI, Alibaba Cloud Qwen (incl. Qwen-Audio-4), Soniox, Mistral, TypeSafe Jev | Proprietary cloud APIs with your own API key; zero model weights or shared keys are bundled |

**Responsibility & Disclaimer:** AirTranslate's [Apache-2.0](LICENSE) license (including §§7–8 warranty disclaimer and limitation of liability) covers **only AirTranslate's client code**. Users or deploying organizations are solely responsible for verifying commercial/non-commercial eligibility, complying with each provider's terms and prohibited-use policies, obtaining speaker consent, and covering billing when connecting BYOK cloud APIs or downloading optional third-party models. This is informational, not legal advice.

[Model and open source credits](THIRD_PARTY_NOTICES.md) lists the bundled llama.cpp runtime, code adapted from FluidAudio and eg2-transcribe, optional Hy-MT, Cohere, KoASR and EmbeddingGemma downloads (including the Gemma Prohibited Use Policy), and the full BYOK license/terms matrix for every cloud provider (including Microsoft MAI commercial APIs vs. MAI Labs, OpenAI, Google Gemini, Meta, Nari, xAI, Alibaba Cloud Qwen, Soniox, Mistral AI, and TypeSafe Jev). No cloud model weights are bundled in AirTranslate. It also identifies the tools used for verification, including Whisper base.en.

AirTranslate is an independent open-source project and is not affiliated with Apple, OpenAI, Google, Meta, Microsoft, Nari, SpaceXAI (xAI), Alibaba Cloud, Soniox, or Mistral AI.
