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

## Release verification

On an Apple Silicon Mac, use a clean clone with tags, Xcode 27 or later, CMake and Python 3.9 or later. Run the local [release harness](../script/release_harness.sh) from the repository root.

```bash
./script/release_harness.sh build
./script/release_harness.sh verify Release/product
```

`build` runs the packaging checks, two sets of 20 stress tests, the full Swift and Python suites, the release build and the artifact checks. It uses ad-hoc signing for the public open-source build. The packaging script regenerates the current version's products in `Release/product`. The separate `verify` command rechecks an existing directory without rebuilding. Both commands run locally and leave GitHub settings, tags and releases untouched.

The six files are two ZIPs, two DMGs and two checksum files. [The portable release verifier](../script/verify_release_set.py) compares ZIP payloads and permissions, checks the app version and build, and compares packaged credits and licenses to both the source files and their recorded resource hashes. The native harness also checks the mounted image, app and helper architectures, code signatures and entitlements.

Use the same source revision and metadata as the build. To check an existing set against a GitHub draft before publishing, run the following commands from the repository root.

```bash
source script/app_metadata.sh
draft_url="$(gh release view "v$VERSION" --json apiUrl --jq .apiUrl)"
gh api "$draft_url" > Release/product/release.json
python3 script/verify_release_set.py --github-json Release/product/release.json --draft
```

After publication, fetch `repos/himomohi/AirTranslate/releases/latest` into the same JSON file and rerun without `--draft`. This checks the public URLs, asset names, upload state, sizes and SHA-256 digests used for in-app updates. The corresponding GitHub Actions workflow is [Release Verify](../.github/workflows/release-verify.yml).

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
