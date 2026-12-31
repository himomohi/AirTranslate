# AirTranslate Privacy Notice Draft

AirTranslate transcribes and translates audio playing on the user's Mac.

AirTranslate is an independent open-source project and is not affiliated with Apple, OpenAI, Google, Meta, Microsoft, Nari Labs, SpaceXAI (xAI), or Alibaba Cloud.

## Data Handling

- AirTranslate does not require an account.
- AirTranslate has no developer-operated relay or backend server. This does not mean optional provider modes are offline: when enabled, they send the audio or text needed for the selected feature directly to the corresponding external API.
- AirTranslate does not include analytics, ads, tracking SDKs, or telemetry SDKs.
- Captured audio is used for live transcription and translation while the user has capture running.
- Transcript file saving is off by default. When the user enables **Save Transcript Files**, saved transcripts are stored locally as plain-text files under the user's `~/Library/Application Support/AirTranslate/Transcripts` directory.
- Settings are stored locally with macOS app preferences.

## Software Updates (1.19.0+)

AirTranslate reads public release metadata from GitHub when the main window opens and when you check for updates. It compares the installed version on your Mac. Choosing **Download Update** fetches the selected DMG from GitHub and verifies its size and SHA-256 digest. These requests use no account or API key and include no audio, transcripts, or translation settings.

## Apple System Services

AirTranslate uses Apple system frameworks, including ScreenCaptureKit, Speech, and Translation.

Speech recognition and language assets may be processed or downloaded through Apple-managed system services. AirTranslate does not send audio, transcripts, or translations to a server operated by this app's developer.

## Optional Jev Candidate Selection (1.16.0+)

Jev is experimental and off by default. When explicitly enabled for Apple transcription with translation, AirTranslate sends final recognition candidates, source/target languages, and recent transcript context directly to TypeSafe over HTTPS. Context includes up to six earlier segments and is limited to 1,000 UTF-8 bytes. Each candidate is limited to 4,000 UTF-8 bytes, with the original and up to three alternatives. Audio is not sent to Jev. Up to four already queued segments may share a request.

The user supplies a TypeSafe key stored in a separate device-local macOS Keychain item. It is sent in the API request header. The HTTP session has no persistent cookie storage or disk response cache, and redirects are rejected. Uncertain, missing, invalid, failed, or timed-out selections preserve the original transcript. TypeSafe's account, data handling, retention, quotas, pricing, and service terms apply; those service-side behaviors are not established by local checks.

Apple protected terms and the translation-quality preference are stored locally in app preferences. They apply to Apple's system text-translation workflow. See [Apple translation and Jev setup](../docs/apple-translation-options.md).

## Optional OpenAI GPT Mode

GPT mode is optional and works only after the user provides an OpenAI API key.

When GPT mode or an OpenAI translation model is enabled, AirTranslate sends the necessary audio or text to OpenAI's API to produce realtime transcription, translation, or translated audio output.

OpenAI API keys are user-provided runtime data. AirTranslate stores them in macOS Keychain and does not include API keys in the source tree, release scripts, or generated release bundles.

## Optional Gemini Live and Transcription Modes

Gemini Live Translate and Gemini 3.5 Transcribe Live are optional and work only after the user provides a Gemini API key.

When either Gemini mode is enabled, AirTranslate sends the audio needed for the selected live translation or source-only transcription feature directly to the Google Gemini API. Gemini 3.5 Transcribe Live automatically detects the spoken language and returns source captions rather than translations.

Gemini API keys are user-provided runtime data. AirTranslate stores them in macOS Keychain and does not include API keys in the source tree, release scripts, or generated release bundles.

## Optional Gemini Speech Output (1.13.0+)

When the user selects a Gemini 3.8 TTS model for translated speech output, AirTranslate sends stable translated text directly to the Google Gemini API and receives generated audio for playback. This speech-output path sends translated text, not microphone or system audio. Apple system speech remains local. Gemini speech output is not added to realtime audio-provider sessions that already synthesize speech, which avoids duplicate output.

The Gemini API key remains in macOS Keychain and is sent to Google in the API request header. Google's account, data handling, quota, pricing, and service terms apply. Live authentication, billing, retention behavior, output quality, and latency depend on the user's Google account and service availability and are not verified by local tests.

## Optional Meta Scribe Mode

Meta Scribe is optional and works only after the user provides a Meta API key.

When Meta Scribe is enabled, AirTranslate sends the audio needed for Muse Voice Transcribe realtime transcription, speaker labels, and 25-language code-switching directly to Meta's API, then applies AirTranslate's existing translation layer locally or through the separately selected translation path.

Meta API keys are user-provided runtime data. AirTranslate stores them in macOS Keychain and does not include API keys in the source tree, release scripts, or generated release bundles.

## Optional Azure MAI Transcription

Azure MAI is optional and works only after the user provides the selected Microsoft resource's endpoint and API key. MAI-Transcribe-2-Streaming also requires the Foundry deployment name.

When Azure MAI is enabled, AirTranslate sends audio in the selected source language to Azure Speech MAI-Transcribe-2 in 5-second segments, or streams 16 kHz mono audio to Microsoft Foundry for MAI-Transcribe-2-Streaming. Streaming displays intermediate source captions and uses Apple Translation for finalized text. Microsoft charges apply separately, and service availability depends on the user's resource and deployment.

Microsoft resource keys are user-provided runtime data. AirTranslate stores them in macOS Keychain and sends them in the API request header. Keys are not included in the source tree, release scripts, or generated release bundles. Resource endpoints and the Foundry deployment name are stored locally with macOS app preferences.

## Optional MAI Voice Output (1.15.0+)

When the user selects MAI-Voice-2.1 or MAI-Voice-2.1-Flash for translated speech, AirTranslate sends stable translated text directly to OpenRouter and receives generated audio for playback. This path does not send microphone or system audio. AirTranslate reads OpenRouter's public voice catalog to match the chosen voice to the target language. Realtime audio providers continue using their own speech output.

The user supplies an OpenRouter API key, stored in a separate device-local macOS Keychain item and sent only in the authorization header. OpenRouter and its model provider's account access, data handling, retention, quotas, pricing, and service terms apply. Real-account authentication, billing, voice quality, and latency remain unverified.

## Optional Nari STT

Nari STT is optional. When selected and started, it sends microphone or system
audio directly to Nari's API for Qwen3-ASR transcription. The user supplies their
own Nari API key, stored in a separate, device-local macOS Keychain item. Only
model and language-detection preferences are stored in app preferences.

Audio is buffered in memory for streaming and is not automatically replayed after
connection failures. Transcript file saving remains off by default. Optional
translation uses the existing Apple Translation path. Nari's account access,
retention, quotas, and service terms apply to the external service; AirTranslate
does not bundle a shared Nari credential or operate a relay.

## Optional Grok STT (1.10.0+)

When the user selects Grok STT and starts capture, AirTranslate sends microphone
or system audio directly to SpaceXAI's xAI API for `grok-voice-transcribe-2.0`
transcription. The user supplies their own xAI API key, which is stored in a
separate device-local macOS Keychain item. The key is sent only in the API
authorization header, and is not embedded in source, app preferences, or URLs.

Grok is optional and does not change the default engine. Transcript file saving
remains off by default. The provider's account access, retention, quotas, billing,
and service terms apply; AirTranslate does not operate a relay or bundle a shared
credential. See [Grok STT notes](../docs/grok-stt.md) for the implementation and
verification boundaries. Grok STT is included from version 1.10.0.

## Optional Qwen Audio (1.11.0+)

When Qwen LiveTranslate is selected and capture starts, AirTranslate sends the selected microphone or system audio directly to Alibaba Cloud Singapore for the selected realtime model: `qwen3.8-livetranslate-flash-realtime`, `qwen-audio-4-live`, `qwen-audio-3.1-realtime-plus`, `qwen-audio-3.1-realtime-flash`, or `qwen-audio-4-asr-streaming`. Only Qwen3.8 requires a workspace ID; all other Qwen models use the Singapore API key without a workspace ID. When Qwen Audio 4 TTS (`qwen-audio-4-tts`) is selected for translated speech output, AirTranslate sends only the translated text directly to Alibaba Cloud Singapore.

Settings > General also includes Qwen Audio File Transcription (`qwen-audio-4-asr` synchronous for up to 5 minutes, and `qwen-audio-3.1-asr-flash-filetrans` asynchronous for up to 12 hours / 2 GB). The user supplies a public HTTPS audio URL; AirTranslate sends that URL to QwenCloud, which fetches the audio. This workflow does not upload a local audio file.

The user supplies a Singapore API key; only Qwen3.8 requires a workspace ID. The key is stored in a dedicated device-local macOS Keychain item and sent only in the authorization header. The workspace ID and output preferences are stored locally. Speech output starts off and its preference is saved independently. Transcript files remain opt-in and contain confirmed Qwen results only.

Alibaba Cloud's account permissions, retention, quotas, pricing, and service terms apply to both workflows. Share only a URL whose audio you are authorized to send to QwenCloud. AirTranslate provides no shared credential or developer-operated relay. Local tests do not verify live authentication, billing, transcription or translation quality, or latency. See [Qwen setup and pricing](../docs/qwen-livetranslate.md).

## Permissions

AirTranslate requests only permissions tied to its core function:

- Screen Recording, because ScreenCaptureKit requires it for system audio capture.
- System Audio Recording, because the app captures audio playing on the Mac.
- Microphone, because the app captures microphone audio only after the user selects Microphone input and starts capture.
- Speech Recognition, because the app converts captured audio into text.

AirTranslate does not request Contacts, Calendar, Photos, Location, browser data, or Full Disk Access.
