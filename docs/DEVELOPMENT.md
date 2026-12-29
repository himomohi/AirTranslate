# AirTranslate Development

AirTranslate is a macOS SwiftPM app. Use the repository scripts first so local app metadata, bundle generation, and verification stay aligned with release packaging.

## Toolchain

Source builds require Xcode 27 with the macOS 27 SDK and Swift 6.4 or later for the speech input converter. The deployment target remains macOS 26, with newer system APIs guarded by runtime availability. Select the intended Xcode installation before running the commands below.

## Model and dependency updates

When a model or native dependency changes, update [model and open source credits](../THIRD_PARTY_NOTICES.md) and [NOTICE](../NOTICE) with the source, pinned revision, license and any adaptations. Keep provider services and test-only tools separate from shipped code. Check the original license at that revision and update [bundle notices](../script/install_notices.sh) if the text changes.

Run `python3 -m unittest discover -s script/tests -p test_model_notices.py -v` to check the model references and packaged notice files without downloading weights.

## Common Commands

Run the app bundle:

```bash
./script/build_and_run.sh
```

Build and verify launch:

```bash
./script/build_and_run.sh --verify
```

View logs:

```bash
./script/build_and_run.sh --logs
```

Reset development permissions for the local build:

```bash
./script/build_and_run.sh --reset-permissions
```

SwiftPM checks:

```bash
swift build
swift test
```

Release build:

```bash
swift build -c release
```

## Version Metadata

The app version and build number live in:

```text
script/app_metadata.sh
```

## Key Implementation Areas

- `SystemAudioCapture`: captures Mac system audio through ScreenCaptureKit. When the user turns on the system-wide audio tap (off by default), `ProcessTapAudioCapture` adds FaceTime and iPhone calls answered on the Mac, which ScreenCaptureKit leaves out.
- `LiveSpeechTranscriber`: streams speech recognition through Apple Speech.
- `AppleTranslationService`: isolates Apple Translation work.
- `OpenAIRealtimeTranscriber`: handles optional OpenAI realtime translation and transcription events.
- `GeminiLiveTranslationService`: handles optional Gemini Live Translate and Transcribe Live sessions.
- `MetaVoiceTranscribeService`: handles optional Meta Scribe sessions.
- `AzureMAITranscriber`: handles optional Azure MAI-Transcribe-2 REST segments.
- `NariRealtimeTranscriber`: handles optional Nari Qwen3-ASR realtime transcription.
- `TranslationSessionStore`: coordinates capture, transcript state, translation, saving, and playback.
- `APIKeySettingsView`: manages OpenAI, Gemini, Meta, Azure, and Nari keys.
- `CaptionBoardView`: displays live transcript, translation, controls, and audio meter.
- `TranscriptLibraryView`: manages saved transcript files.
- `FloatingCaptionWindowController`: owns floating caption window lifecycle.
