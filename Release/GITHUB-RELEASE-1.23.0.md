# AirTranslate 1.23.0

AirTranslate adds optional **Cohere Transcribe 2.0** for live captions and audio-file transcription on your Mac. It also fixes quitting immediately after stopping Hy-MT2 translation.

- **Live captions and translation.** Select Cohere in the on-device mode picker. Transcribe in 14 languages with optional language detection and choose Clean or Verbatim text. Live captions can use Apple on-device translation.
- **Local audio files.** Choose a file of up to 60 minutes or 2 GB in Settings > General, then copy or save the transcript as text.
- **Models and privacy.** Download the Nano (~505 MB) or Full (~4.1 GB) model in Settings > General. Audio and transcript text stay on your Mac. Cohere does not require an API key.
- **Cohere reliability.** Opening model settings during a check keeps the current check running. Quitting saves confirmed captions when transcript saving is enabled and ignores late results.
- **Hy-MT2 shutdown.** The app waits for capture and model cleanup before quitting after Stop. [Issue #24](https://github.com/himomohi/AirTranslate/issues/24)
- **Saved transcripts.** Quitting after a local Cohere or Hy-MT2 session avoids creating a duplicate transcript.

## 한국어 요약

- Cohere Transcribe 2.0으로 실시간 음성과 오디오 파일을 14개 언어로 기기에서 전사합니다. 실시간 자막에 Apple 온디바이스 번역도 사용할 수 있습니다.
- 설정 > 일반에서 Nano(약 505 MB) 또는 Full(약 4.1 GB) 모델을 받으면 API 키 없이 사용할 수 있습니다.
- 설정 화면을 여러 곳에서 열어도 모델 확인을 이어가며, 기록 저장을 켜면 앱 종료 시 확정된 Cohere 자막을 보존합니다.
- Hy-MT2 번역을 정지한 직후 앱을 종료해도 오디오 캡처와 모델 정리를 마친 뒤 종료합니다.

## Compatibility and downloads

Requires macOS 26 or later. The DMG and ZIP are ad-hoc signed and unnotarized. If macOS blocks the first launch, follow the [installation guide](https://github.com/himomohi/AirTranslate/blob/master/docs/GETTING-STARTED.md).

- [Latest stable DMG](https://github.com/himomohi/AirTranslate/releases/latest/download/AirTranslate.dmg)
- [AirTranslate 1.23.0 ZIP](https://github.com/himomohi/AirTranslate/releases/download/v1.23.0/AirTranslate-1.23.0.zip)
- [Version 1.23.0 release](https://github.com/himomohi/AirTranslate/releases/tag/v1.23.0)
- [AirTranslate repository](https://github.com/himomohi/AirTranslate)

Version **1.23.0 / build 1230**.
