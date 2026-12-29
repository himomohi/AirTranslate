# AirTranslate Getting Started

This guide covers installation, first-launch permissions, provider setup, and the first caption session.

## Install The Public Build

1. Download the latest public DMG from [GitHub Releases](https://github.com/himomohi/AirTranslate/releases/latest).
2. Open the DMG. Drag the AirTranslate icon onto the Applications folder in the same window. If the window is in list view, drag the app onto the Applications row.
3. Wait for the copy to finish, eject the disk image, then open AirTranslate from Applications.
4. If macOS blocks the app, verify the download source and checksum, then follow [Apple’s instructions for opening an app from an unknown developer](https://support.apple.com/guide/mac-help/mh40616/mac): open **System Settings > Privacy & Security** and use **Open Anyway** for AirTranslate if you choose to allow it.

The current public DMG and ZIP are ad-hoc signed and not Apple-notarized. macOS may show an unidentified-developer warning on first launch, and TCC permission inheritance is not guaranteed across updates.

## Update AirTranslate

1. Choose **AirTranslate > Check for Updates…** from the menu bar, or select the version badge at the bottom left of the main window. AirTranslate also re-checks automatically every 6 hours when you return to an idle window, and displays live footer status pills (**Update available**, **Downloading…**, **Restart ready**).
2. With translation stopped and the caption board empty, choose **Update and Restart** to download, verify and install. AirTranslate checks the official disk image’s size and SHA-256 and opens one copy after the existing app quits.
3. To keep working or review existing captions first, choose **Download Only**. If you start translating or captions appear during the download, installation waits and the footer switches to **Restart ready**. Save any captions you need, stop translation and choose **Update and Restart**.
4. If a certificate-signed installation has a different signing identity from the update, choose **Keep Current Version** or **Update and Restart Anyway**. The decision applies only to this download. macOS can request permissions again.

**Upgrading from 1.27.1 or earlier?** Install the current version manually once. Choose **Open Installer** or [download the DMG](https://github.com/himomohi/AirTranslate/releases/latest/download/AirTranslate.dmg), quit AirTranslate, and drag the new app into Applications. Launch it from Applications. Follow the same steps if the app is on a disk image, you lack write access, or macOS prevents the restart.

If macOS blocks the replacement, the helper offers **Restore Previous Version** and **Retry**. Follow [Apple’s guidance](https://support.apple.com/guide/mac-help/mh40616/mac) before retrying. If you choose to restore, or the retry fails and no copy is running, the helper tries to reopen the previous version. It removes the old copy after a confirmed launch. Check the version in the main window after restarting.

The update check uses public GitHub release metadata and requires no API key.

**Keeping permissions across local builds.** Keep the same bundle identifier and use the same Apple signing identity for each build. On a certificate-signed installation, AirTranslate checks the incoming app against the installed app’s [macOS designated requirement](https://developer.apple.com/documentation/technotes/tn3127-inside-code-signing-requirements/). If the signing identity changes, the current app stays open until you decide. An Apple developer account is optional for open-source builds.

## Verify The Download

Download `AirTranslate.dmg.sha256` next to the DMG, then compare:

```bash
shasum -a 256 AirTranslate.dmg
cat AirTranslate.dmg.sha256
```

## First Launch

Open **Settings > Permissions > Set Up Permissions** to start setting up the selected audio input and engine. Confirm the macOS prompts as they appear. AirTranslate skips allowed permissions and opens the corresponding System Settings pane when an existing denial needs to be changed. Return to AirTranslate after allowing access to continue the setup. macOS may ask you to reopen AirTranslate after granting screen recording access.

The selected capture flow determines which permissions are needed:

- **Screen & System Audio Recording** for Mac audio
- **Microphone** for microphone input
- **Speech Recognition** for Apple speech recognition, including Hy-MT2 mode

Screen Recording is required because ScreenCaptureKit provides the system-audio capture path. The **Screen & System Audio Recording** row shows the screen recording access AirTranslate checks before starting capture. If macOS also lists AirTranslate under **System Audio Recording Only**, enable AirTranslate under **Screen & System Audio Recording** for this workflow. AirTranslate does not save screen frames as recordings.

Mac Audio leaves out FaceTime calls and iPhone calls answered on the Mac. To caption them, turn on **Settings > Audio > System-Wide Audio Tap (Includes Calls)** before starting capture. It is off by default. The tap is not limited to calls: it captures everything the Mac plays except AirTranslate's own sound, and the captured audio may be sent to the selected cloud engine when one is in use. macOS may ask for System Audio Recording access the first time.

To check audio input, choose **Mac Audio** in the main window, start capture, and play a video with speech. Before the first caption, AirTranslate shows **Waiting for Mac audio** while the input is quiet and **Receiving Mac audio** when it detects sound. If it keeps waiting, check the player's mute and volume controls. Captions appear once speech is recognized.

Open **Settings → Permissions** and choose **Show in Finder** to locate the running app. The input status distinguishes waiting for samples from quiet audio. When troubleshooting permissions, check which app copy is running. Older or differently signed builds can share `dev.appcaster.AirTranslate` while macOS keeps separate permission identities for them. Launch the intended copy before checking its permissions.

## Choose A Workflow

The **Ready** filter checks the local model, relevant language assets and provider configuration. Account access is checked when a provider session starts.

During capture, select the status icon to see the time from the first audible input (at least −55 dB) to the first caption and translation. Previews count. The queue value covers the first queued translation request until work starts. A dash means that interval was unavailable. These timings stay in memory.

Under **Settings → Transcript**, keep the default 12 turns per page or choose 30, 60 or all. Use **Earlier captions** and **Newer captions** to browse during capture. The jump-to-latest button resumes following new turns.

- **Apple Mode** uses local transcription and translation. Choose the source language manually. For films, start with **Realtime** (the waveform icon) and set floating captions to **Translation**. Choose **Original + Translation** to see both languages. **Quality first** is available on macOS 26.4 and later. **Fast Captions** uses shorter recognition context and realtime translation, which can reduce accuracy. A selection made during capture applies to the next capture.
- **Cohere Transcribe 2.0** runs locally. With fast captions and a fixed input language, **Translation preview** can show a phrase that matched two successive recognition results. Leave it off for confirmed translations only. The app saves and speaks only confirmed translations.
- **Transcribe Only:** source captions without translation.
- **OpenAI Audio, Gemini, Meta, Azure, or Nari:** optional provider modes that require user-supplied keys.
- **Grok STT (1.10.0+):** Grok Voice Transcribe 2.0 transcription with your own SpaceXAI (xAI) key. Select Grok STT after adding the key in API Keys. See [Grok STT notes](grok-stt.md).
- **Qwen LiveTranslate (1.11.0+):** Add your Alibaba Cloud Singapore API key, then choose Qwen LiveTranslate in the mode picker. Qwen3.8 also requires a workspace ID; Qwen Audio 3.1 Realtime Plus uses the key without one. Choose the model in Settings > General. Original transcripts and translations arrive directly from Qwen. Speech output is optional and initially off; Apple language packs are not needed for this mode.
- **Qwen Audio Filetrans (1.12.0+):** In Settings > General, submit a public HTTPS audio URL for asynchronous transcription. QwenCloud fetches the URL; the app does not upload a local audio file in this workflow. See [Qwen setup and pricing](qwen-livetranslate.md).
- **MAI-Transcribe-2-Streaming (1.15.0+):** In API Keys > Azure / Microsoft Foundry, choose the streaming model and enter the resource endpoint, resource key, and deployment name. Select Azure MAI for intermediate source captions and Apple translation of finalized text.
- **MAI Voice 2.1 / Flash (1.15.0+):** In Settings > Output, choose a translated-speech model and an automatic or target-language voice. Configure an OpenRouter key in API Keys. These models speak translated text; realtime audio providers keep their native output. See [MAI setup](microsoft-mai-audio.md).

Provider keys are managed in **Settings > API Keys**. A configured key means AirTranslate has local provider settings; it does not prove provider account authorization until a session starts.

## Apple Translation and Jev (1.16.0+)

Settings > General > Apple translation offers Realtime (default), Quality first, and protected terms on macOS 26.4+. Failed quality-first requests return to realtime for that language pair until restart. If a protected term is changed, its segment stays in the original language.

Experimental Jev candidate selection is separate and starts off. Add your own TypeSafe key in API Keys, then enable Jev in General only if you agree to send final recognition candidates and recent transcript context to TypeSafe. API usage and up to 1.2 seconds of response waiting per request are added. Uncertain or failed selections keep the original. See [configuration and data handling](apple-translation-options.md).

## Download Local Language Assets

Choose the source and target languages first, then open **Settings > Assets**. The speech recognition pack and translation language pack are separate. Use **Download** or **Retry** on the translation pack and approve the language download in the macOS prompt. AirTranslate refreshes the status when the download finishes; a cancelled or failed request can be retried.

If a system download cannot finish, check your connection and use **System Settings > General > Language & Region > Translation Languages** to manage the language packs. Download both languages in your selected pair. See [Apple's language download guide](https://support.apple.com/en-euro/guide/mac-help/-mchldd8b3c15/mac).

## Floating Captions

Show or hide floating captions from the main window, menu bar, or ⌘⇧C. The overlay displays caption text only and stays invisible when empty; it has no background, toolbar, status text, or hover resize controls.

Use Settings > Floating Captions for five text styles, font and color, width, line spacing, ordering, persistence, and reset. Preview sample captions without recording. Caption Stability remains a separate readability timing control.

Choose **Floating only** to start or resume capture and minimize the main window after startup succeeds. Startup failures leave the main controls available. Use the menu bar or app menus for start/stop and pause/resume. The combined main-and-floating view does not start a new session by itself. The previous-caption block remains for up to eight seconds and two lines.

## Transcript Files

Transcript file saving is off by default. Enable **Save Transcript Files** in Settings when you want dated `.txt` files under:

```text
~/Library/Application Support/AirTranslate/Transcripts/*.txt
```

When file saving is off, transcript text stays in memory for the current session and Stop or app quit does not create transcript files.


Open **Library** to edit saved text in a separate window. The source and translation stack when space is limited. Search looks at titles by default. Turn on **Include text** to search the saved source and translation files locally. Choose a matching transcript and press ⌘G to move through matches in both editors.
