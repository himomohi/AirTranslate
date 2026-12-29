# AirTranslate 1.32.1

This patch reduces temporary allocations during system-wide audio capture, keeps input labels visible and improves keyboard access to the documentation.

## What changed

- The optional system-wide audio tap reuses its conversion buffers and groups mono samples into 20 ms packets. Each packet retains its own audio while the tap fills the next one.
- The Hy-MT preview, Azure MAI deployment name and Qwen audio URL keep their localized labels after you enter a value.
- The [website](https://himomohi.github.io/AirTranslate/) keeps keyboard focus in view on small screens and makes selected controls easier to distinguish. The introduction has a skip link and a clearer heading order.
- [Model and open source credits](https://github.com/himomohi/AirTranslate/blob/v1.32.1/THIRD_PARTY_NOTICES.md) identify the sources, versions and licenses of all seven optional model downloads. The app includes the Hy-MT3 license. Model weights are downloaded separately on request.

## 한국어 안내

- 선택 기능인 시스템 전체 오디오 탭이 변환 버퍼를 재사용합니다. 다음 20ms 분량의 음성을 채우는 동안 이전 패킷의 음성은 그대로 유지됩니다.
- Hy-MT 미리보기, Azure MAI 배포 이름, Qwen 오디오 URL은 값을 입력한 후에도 항목 이름이 표시됩니다.
- 작은 화면에서 문서 상단 메뉴가 키보드 초점을 가리지 않도록 수정했습니다. 선택한 항목을 밑줄과 명암으로 표시하고 소개 페이지에 본문 바로가기를 추가했습니다.
- [모델과 오픈소스 출처](https://github.com/himomohi/AirTranslate/blob/v1.32.1/THIRD_PARTY_NOTICES.md)에 선택 설치 모델 7종의 출처와 고정 버전, 라이선스를 명시하고 앱에 Hy-MT3 라이선스 원문을 추가했습니다.

## Install and update · 설치 및 업데이트

Use **AirTranslate → Check for Updates…** or download the DMG. Requires Apple Silicon and macOS 26 or later. This open-source build is ad-hoc signed and has not been notarized by Apple. See the [installation guide](https://github.com/himomohi/AirTranslate/blob/v1.32.1/docs/GETTING-STARTED.md).

**AirTranslate → 업데이트 확인…** 또는 아래 DMG를 이용하세요. Apple Silicon 및 macOS 26 이상이 필요합니다. 이 오픈소스 빌드는 임시 서명 방식이며 Apple 공증을 받지 않았습니다.

- [AirTranslate 1.32.1 DMG](https://github.com/himomohi/AirTranslate/releases/download/v1.32.1/AirTranslate-1.32.1.dmg) · [SHA-256](https://github.com/himomohi/AirTranslate/releases/download/v1.32.1/AirTranslate-1.32.1.dmg.sha256)
- [AirTranslate 1.32.1 ZIP](https://github.com/himomohi/AirTranslate/releases/download/v1.32.1/AirTranslate-1.32.1.zip)
- [Changes since 1.32.0](https://github.com/himomohi/AirTranslate/compare/v1.32.0...v1.32.1)

Version **1.32.1 / build 1321**.
