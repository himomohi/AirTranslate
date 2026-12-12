# AirTranslate 1.27.1

[Watch the 64-second walkthrough · 64초 소개 영상](https://github.com/himomohi/AirTranslate/releases/download/v1.27.1/AirTranslate-1.27.1-intro.mp4) · [English subtitles](https://github.com/himomohi/AirTranslate/releases/download/v1.27.1/AirTranslate-1.27.1-intro.en.srt) · [한국어 자막](https://github.com/himomohi/AirTranslate/releases/download/v1.27.1/AirTranslate-1.27.1-intro.ko.srt)

See how floating captions handle a late correction in 1.27.0 and 1.27.1, then watch two short replies stay above the next line. The video also compares transcript searches and shows how to browse earlier captions and use translation previews. English and Korean captions appear throughout.

![AirTranslate 1.27.0 and 1.27.1 compared](https://raw.githubusercontent.com/himomohi/AirTranslate/v1.27.1/docs/assets/airtranslate-1.27.1-before-after.png)

## Live translation

- Choose the waveform in Apple Mode to return to **Realtime**. For films, open **Floating Captions** and select **Translation** to show only the translated dialogue.
- In Apple’s default realtime mode, short replies such as “Really?” and “Wait!” can be translated before the usual wait for silence when the queue is free and speech output is off.
- If Apple confirms a line while its translation is still in progress, the next line no longer cancels that translation. You can read the end of a sentence even when the next speaker starts right away.
- When Apple recognizes several lines together, floating captions can show the preceding translation while the next one is on its way. The default window fits two short replies above the current line. Once the new translation appears, an older reply cannot replace it.
- Korean captions keep short phrases such as “다 왔어요.” together.
- If the window takes time to redraw, that time counts toward the pause before a translation or the next caption appears.
- New words appear at full contrast in the main window. In Apple mode, a late correction to the previous line no longer removes the next translation from floating captions. Retracted words stay off screen.
- Fixed the OpenAI realtime translation session request. Recognized configuration errors now name the affected field without exposing the provider’s raw message. [#29](https://github.com/himomohi/AirTranslate/issues/29)
- For long OpenAI, Gemini and Qwen captions, the app can skip updating the unchanged side of a bilingual caption.
- Cohere uses less temporary memory to prepare each audio window and skips redundant work before decoding.
- With Cohere fast captions and a fixed input language, enable **Translation preview** to see a stable phrase before the sentence ends. This option is off by default. Only confirmed translations are saved or spoken.
- The Engine Hub checks local assets, language support and provider settings before marking an engine ready. Open **Settings → Permissions** to locate the running copy and check its input signal.
- Select the status icon to see time to the first caption and translation and the first local queue wait. A dash means a measurement is unavailable.

## Reading and finding captions

- Browse earlier turns while capture continues. Choose 12 (default), 30, 60 or all turns under **Settings → Transcript**. [#26](https://github.com/himomohi/AirTranslate/issues/26)
- Resize the Saved Transcripts window or use a narrow stacked layout. Enable **Include text** to search both languages, select a record and press ⌘G for the next match. [#27](https://github.com/himomohi/AirTranslate/issues/27)

## 한국어 요약

- Apple 기본 모드에서 파형 아이콘을 누르면 **실시간**으로 돌아갑니다. 영화를 볼 때 플로팅 자막에서 **번역**을 고르면 번역된 대사만 표시됩니다.
- Apple 기본 모드에서 읽어주기를 끄고 번역 대기열이 비어 있으면 “Really?”나 “Wait!”처럼 끝이 뚜렷한 짧은 대사를 무음 구간을 기다리지 않고 번역할 수 있습니다.
- 다음 화자가 바로 말을 시작해도 확정된 대사의 번역을 끝까지 이어갑니다. 여러 대사가 한꺼번에 인식되면 기본 크기의 창에서 짧은 대사 두 줄을 새 자막 위에 남깁니다. 새 번역이 나온 뒤에는 이전 대사로 돌아가지 않습니다.
- 한국어 자막에서 “다 왔어요.”처럼 한 호흡으로 읽는 말을 ‘다’ 뒤에서 끊지 않습니다.
- 화면을 그리는 동안 이미 지난 시간만큼 번역이나 다음 자막을 더 기다리지 않도록 했습니다.
- 기본 모드에서 앞 대사의 교정이 늦게 와도 다음 대사의 번역이 플로팅 자막에 남습니다. 잘못 인식했다가 철회한 단어가 다시 나타나지 않도록 했습니다. 메인 창에서는 새 글자가 처음부터 선명하게 보입니다.
- OpenAI 실시간 번역 요청 오류를 수정하고, 엔진별 언어와 설치 상태를 반영해 사용 가능 여부를 표시합니다. 설정의 권한 화면에서 실행 중인 앱과 입력 신호를 확인할 수 있습니다.
- OpenAI·Gemini·Qwen의 긴 자막에서 원문이나 번역 중 바뀌지 않은 쪽의 표시 범위를 재사용합니다.
- Cohere가 음성을 처리할 때 사용하는 임시 메모리와 중복 계산을 줄였습니다. 입력 언어를 지정하고 빠른 자막을 사용하면 **임시 번역**을 켤 수 있습니다. 기본값은 꺼짐이며 저장·음성 출력에는 확정 번역만 사용합니다. 상단 상태 아이콘을 누르면 첫 자막과 번역에 걸린 시간도 확인할 수 있습니다.
- 기본 12개 발화를 유지하면서 30개·60개·전체 보기와 이전 자막 탐색을 지원합니다. 저장된 기록 창은 크기를 바꿀 수 있고 **본문 포함** 검색과 ⌘G로 원문·번역문을 찾을 수 있습니다.

## Compatibility and downloads

Requires macOS 26 or later. The DMG and ZIP contain an ad-hoc signed app without Apple notarization. If macOS blocks the first launch, follow the [installation guide](https://github.com/himomohi/AirTranslate/blob/master/docs/GETTING-STARTED.md).

- [Latest stable DMG](https://github.com/himomohi/AirTranslate/releases/latest/download/AirTranslate.dmg)
- [AirTranslate 1.27.1 ZIP](https://github.com/himomohi/AirTranslate/releases/download/v1.27.1/AirTranslate-1.27.1.zip)
- [Version 1.27.1 release](https://github.com/himomohi/AirTranslate/releases/tag/v1.27.1)
- [AirTranslate repository](https://github.com/himomohi/AirTranslate)

Version **1.27.1 / build 1271**.
