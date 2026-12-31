<p align="center">
  <img src="docs/assets/airtranslate-readme-hero.png" alt="AirTranslate" width="720">
</p>

# AirTranslate

회의, 영상, 강의, 인터뷰, 스트림을 위한 Mac 오디오 실시간 자막 및 번역 앱.

<p align="center">
  <a href="https://github.com/himomohi/AirTranslate/releases/latest/download/AirTranslate.dmg"><img alt="Download AirTranslate.dmg" src="https://img.shields.io/badge/Download-AirTranslate.dmg-2EA44F?style=for-the-badge&logo=apple&logoColor=white"></a>
  <a href="https://github.com/himomohi/AirTranslate/releases/latest"><img alt="Latest public release" src="https://img.shields.io/github/v/release/himomohi/AirTranslate?style=for-the-badge&label=Latest"></a>
  <a href="LICENSE"><img alt="License: Apache 2.0" src="https://img.shields.io/badge/License-Apache%202.0-blue?style=for-the-badge"></a>
</p>

<p align="center">
  <a href="README.md">English</a> ·
  한국어 ·
  <a href="README.ja.md">日本語</a> ·
  <a href="README.zh-CN.md">中文</a> ·
  <a href="CHANGELOG.md">변경 이력</a> ·
  <a href="docs/GETTING-STARTED.md">시작 안내</a> ·
  <a href="THIRD_PARTY_NOTICES.md">모델 출처와 라이선스</a>
</p>

AirTranslate는 Mac에서 재생되는 소리를 캡처해 실시간으로 전사하고, 번역 흐름을 선택하면 번역하며, 필요하면 다른 앱 위에 플로팅 자막을 유지합니다. Apple 기본 모드는 계속 로컬 우선 기본 경로입니다. 클라우드 엔진은 선택형이며 해당 제공자 키를 설정하면 사용할 수 있습니다.

## 다운로드

최신 릴리스 **v1.33.0** · [데모 영상 보기](https://github.com/himomohi/AirTranslate/blob/master/docs/assets/airtranslate-readme-demo.mp4)

> 싱가포르 QwenCloud API 키(워크스페이스 ID 불필요)로 동작하는 **Qwen-Audio-4** 시리즈 4종(`qwen-audio-4-live`, `qwen-audio-4-asr-streaming`, `qwen-audio-4-asr`, `qwen-audio-4-tts`)을 추가하고, 앱 **설정 > 정보**에 **라이선스 및 모델 약관** 화면(번들 `THIRD_PARTY_NOTICES.md` 포함)을 신설했습니다. 또한 **Microsoft MAI** 상업용 API와 개인용 MAI Labs 웹 체험판의 구분, Public Preview 무 SLA, **EmbeddingGemma 2** 금지 사용 정책 안내를 앱과 문서에 명시하고, Qwen ASR 스트리밍 전사 전용 전환/준비 상태 버그 수정 및 4개 언어 README 라이선스 요약 표를 개선했습니다.

- [AirTranslate.dmg 다운로드](https://github.com/himomohi/AirTranslate/releases/latest/download/AirTranslate.dmg)
- [AirTranslate-1.33.0.zip 다운로드](https://github.com/himomohi/AirTranslate/releases/download/v1.33.0/AirTranslate-1.33.0.zip)
- [AirTranslate.dmg.sha256 다운로드](https://github.com/himomohi/AirTranslate/releases/latest/download/AirTranslate.dmg.sha256)
- [AirTranslate 1.33.0 릴리스 노트](https://github.com/himomohi/AirTranslate/releases/tag/v1.33.0)
- [버전 이력 보기](Release/VERSION-HISTORY.md)

오픈소스 DMG와 ZIP은 ad-hoc 서명 빌드이며 Apple 공증을 받지 않았습니다. 첫 실행이 차단되면 [설치 안내](docs/GETTING-STARTED.md)를 확인하세요. DMG 해시는 다음처럼 확인합니다.

```bash
shasum -a 256 AirTranslate.dmg
cat AirTranslate.dmg.sha256
```

## 앱 업데이트

메뉴 막대의 **AirTranslate > 업데이트 확인…**을 선택하거나 왼쪽 아래 버전 배지를 누르세요. 앱을 오래 켜 둔 경우에도 6시간마다 다시 활성화될 때 자동으로 새 버전을 확인하며, 하단 상태 배지로 **업데이트 가능 · 다운로드 중 · 재시작 준비됨**을 바로 표시합니다. 번역이 멈춰 있고 확인할 자막이 없으면 **업데이트 및 재시작** 한 번으로 설치할 수 있습니다. 공식 DMG의 크기와 SHA-256을 확인하고, 기존 앱이 종료된 뒤 새 앱을 하나만 실행합니다. 계속 작업하려면 **다운로드만**을 선택하세요. 다운로드 중 번역을 시작하거나 자막이 생기면 직접 재시작할 때까지 기다립니다.

업데이트 후 macOS가 권한을 다시 요청할 수 있습니다. 인증서로 서명된 앱에서 서명이 바뀌면 현재 버전을 유지하거나 이번 업데이트만 진행할 수 있습니다.

재시작 버튼이 없거나 읽기 전용 위치에서 실행 중이라면 **설치 파일 열기**를 선택하세요. AirTranslate를 종료하고 새 앱을 응용 프로그램 폴더로 옮기세요.

## 실제 앱

| 미니멀 Focus Stage & 아이콘 콘솔 | 단일 행 Engine Hub |
| :---: | :---: |
| ![AirTranslate workspace](docs/assets/airtranslate-workspace.jpg) | ![AirTranslate Engine Hub](docs/assets/airtranslate-engine-hub.png) |

AirTranslate는 원문 기록과 번역문을 한 작업 공간에 유지하며, 모든 아이콘 제어에 마우스 hover 툴팁과 VoiceOver 레이블을 제공하고, 다른 앱 위에서 볼 수 있는 플로팅 자막 창을 지원합니다.

### 화면 아이콘 한눈에 보기

| 제어 위치 | 의미 |
| --- | --- |
| 버전과 업데이트 상태 배지 | **AirTranslate > 업데이트 확인…** 또는 왼쪽 아래 배지에서 업데이트 확인·다운로드·재시작 준비 상태를 바로 확인합니다. |
| Apple 자막 모드 `∿ / ✨ / ⚡` | 파형 아이콘을 누르면 기본값인 **실시간**으로 돌아갑니다. 빠른 자막은 더 짧은 구간을 인식합니다. 품질 우선은 macOS 26.4 이상에서 지원합니다. 캡처 중 변경은 다음 캡처에 적용됩니다. |
| 중앙 준비 상태 캡슐 | 색상 외 아이콘·텍스트 라벨로 PC 소리 권한·활성 엔진(키 미입력 시 `key.slash.fill`)·플로팅 자막 상태 표시 (클릭 시 설정 또는 토글) |
| 프리셋 도크 (`Apple · Cohere · Gemini 4 · Transcribe`) | 한 줄 원클릭 워크플로 전환 |
| 하단 콘솔 (`▶`, `🔊 / 🎤`, `💬 / 〰`) | 시작/중지(`⌘↩`), 오디오 입력(`PC 소리 / 마이크`), 출력(`번역 / 전사만`) |
| Engine Hub (`⊞ · ✓ · 🖥 · ☁️`) | **사용 가능** 필터는 모델 설치, 언어 지원, 제공자 설정을 확인합니다. 상태 아이콘에서 사유와 분당 요금을 확인하고 `🔑`로 키를 설정할 수 있습니다. |
| 상단 상태 아이콘 | 첫 소리부터 임시 자막을 포함한 첫 원문·번역까지의 시간과 첫 번역 대기 시간을 확인합니다. 측정값이 없으면 — 로 표시합니다. |
| 자막 보드 (`↓ · 🗑 · 🔊`) | 현재 자막 저장, 화면 지우기(저장된 기록 유지), 확정된 번역 카드 다시 듣기. |
| 설정 → 오디오 | 선택형 **시스템 전체 오디오 캡처(통화 포함)**(기본 꺼짐)로 FaceTime 및 Mac에서 받은 iPhone 통화까지 캡처합니다(AirTranslate 자체 소리 제외). |
| 설정 → 출력 | 번역 음성을 재생할 **스피커** 장치를 선택합니다(연결 해제 시 기본 장치로 자동 전환). |
| 설정 → 권한 | 실행 중인 앱을 Finder에서 찾고 소리가 들어오는지 확인합니다. |
| 설정 → 기록 | 페이지당 발화 수는 기본 12개이며 30개·60개·전체도 고를 수 있습니다. 이전 자막을 읽다가 최신 자막으로 돌아올 수 있습니다. |
| 저장소 | 독립 창을 좁히면 두 편집기가 위아래로 배치됩니다. **본문 포함**을 켜서 저장된 원문·번역을 검색하고 선택한 기록에서 ⌘G로 다음 일치 항목을 찾습니다. |
| 플로팅 자막 | 영화를 볼 때는 **번역**을, 두 언어를 함께 보려면 **원문 + 번역**을 선택하세요. 자막 안정화를 **기본**으로 두면 다음 번역이 올 때까지 읽던 문장이 남습니다. Apple 실시간에서는 공간이 충분하면 짧은 대사 두 줄이 새 자막 위에 남습니다. |

## 3단계 시작

1. 앱을 설치하고 실제로 사용할 사본을 실행한 뒤, **설정 > 권한**의 드래그 앤 드랍 안내(또는 **Finder에서 보기**)로 화면 및 시스템 오디오 기록 권한을 허용합니다(인증서 서명 로컬 빌드는 업데이트 후에도 권한이 유지됩니다).
2. 중앙 3아이콘 준비 상태 캡슐을 확인하고 원문·번역 언어와 Apple 기본 모드 또는 원하는 프리셋·Engine Hub 엔진을 고릅니다.
3. **시작** 아이콘(`▶` / `⌘↩`)을 누르고 Mac 오디오를 재생하거나 마이크 아이콘(`🎤`)을 선택한 뒤 메인 화면 또는 플로팅 자막에서 확인합니다.

API 기반 엔진은 **설정 > API 키**에서 키를 설정한 뒤 사용할 수 있습니다. 키가 설정됨은 AirTranslate에 로컬 제공자 설정이 있다는 뜻이며, 서비스 이용 권한은 세션을 시작할 때 확인됩니다.

## 핵심 기능

- ScreenCaptureKit 기반 시스템 오디오 캡처와 내장, Bluetooth, AirPods 마이크 입력.
- Apple 기본 모드는 Apple Speech와 Apple Translation을 사용합니다. 메인 창에서 **실시간**, **품질 우선**, **빠른 자막**을 선택할 수 있습니다.
- API 키 없이 번들된 `llama.cpp` 런타임으로 Apple Speech 자막을 기기에서 번역하는 선택형 **Hy-MT3 1.8B · 7B** 및 **Hy-MT2 1.8B** 로컬 번역(설정 > 일반에서 모델 다운로드).
- 번역 없이 원문 자막만 보는 전사 전용 모드.
- 플로팅 자막, 저장된 기록 보관함, 선택형 번역 음성, 원클릭 언어 바꾸기.
- VoiceOver가 각 자막 카드의 원문과 번역을 읽어 줍니다.
- 배경 스타일 3종(`다크 글래스`, `시네마 다크`, `투명`), 호버 미니 HUD, 다섯 스타일·글꼴·색상·폭·줄 간격·배치·미리보기·저장·초기화를 지원하는 플로팅 자막.
- 기록 파일 저장은 기본으로 꺼져 있습니다. 일반 `.txt` 파일을 Application Support에 남기려면 **Save Transcript Files**를 켭니다.
- 영어, 한국어, 일본어, 중국어 간체 앱 언어.
- 아이콘 중심 미니멀 Focus Stage(3아이콘 준비 상태 캡슐, 권한 복구 **앱 재실행**, 1단어 워크플로 프리셋 4종), SF Symbols 헤더·콘솔 토글, 그리고 **사용 가능** 아이콘 필터와 분당 요금 요약을 갖춘 단일 행 Engine Hub.

## 엔진

| 엔진 | 역할 | 필요 항목 |
| --- | --- | --- |
| Apple 기본 모드 | 기기에서 전사하고 번역합니다. 기본값은 실시간이며 입력 언어는 직접 지정합니다. | 없음 |
| Cohere Transcribe 2.0 (로컬) | 실시간 오디오와 로컬 파일을 14개 언어로 전사하며, 한국어·한영 특화 **KoASR Nano 450M** 모델도 선택할 수 있습니다. 실시간 입력 언어는 자동 감지하거나 직접 지정할 수 있습니다. 빠른 자막 또는 확정 자막만 표시를 선택할 수 있고, 파일 전사의 Clean·Verbatim은 별도로 설정합니다. 실시간 자막은 Apple 온디바이스 번역을 지원합니다. 입력 언어를 지정하고 빠른 자막을 사용하면 **임시 번역**으로 일치한 구절을 먼저 볼 수 있습니다. 기본값은 꺼짐이며 저장과 음성 출력에는 확정 번역만 사용합니다. | 설정 > 일반에서 모델 다운로드 (API 키 불필요). [모델 및 파일 전사 안내](docs/cohere-transcribe-2.md) |
| Hy-MT (로컬) | 번들된 `llama.cpp` 런타임으로 Apple Speech 자막을 기기에서 번역합니다(**Hy-MT3 1.8B / 7B** · **Hy-MT2 1.8B**). | 설정 > 일반에서 모델 다운로드 (API 키 불필요). [로컬 번역 안내](docs/hymt-local-translation.md) |
| OpenAI 음성 | 실시간 번역(`gpt-realtime-translate`), 스트리밍 전사(`gpt-live-transcribe`), 커밋 턴 전사(`gpt-transcribe`, Semantic/Server VAD)를 선택합니다. 입력원별 노이즈 제거, 스트리밍 지연, 다국어 자동 감지, 주제 프롬프트, 키워드 칩을 지원하며, 허용된 설정 오류 코드/항목만 표시하고 서버 메시지 원문은 노출하지 않습니다. | OpenAI. [OpenAI 실시간 안내](docs/openai-realtime.md) |
| Gemini Live | Gemini 4 Live Translate 실시간 음성 번역(기본 실시간 화자 음성 복제, 설정에서 프리셋 음성 선택 가능) 또는 자동 음성 언어 감지를 지원하는 원문 전사 모델을 선택합니다. 원문 전사는 `gemini-transcribe-live-1`을 사용하며 사용자가 입력한 Gemini API 키가 필요합니다. | Gemini |
| Meta Scribe | AirTranslate 번역 전 단계의 화자 라벨 포함 다국어 전사입니다. | Meta |
| Azure MAI | 5초 REST 구간 MAI-Transcribe-2 / **MAI-Transcribe-2.5**(Public Preview, 65개 언어) 또는 중간 자막을 제공하는 MAI-Transcribe-2-Streaming과 Apple 번역. | 리소스 키와 엔드포인트; 스트리밍은 Foundry 배포 이름도 필요 |
| Nari STT | Nari Qwen3-ASR 원문 전사입니다. 마이크나 Mac 오디오를 사용할 수 있습니다. | Nari |
| Grok STT | 마이크나 Mac 오디오의 Grok Voice Transcribe 2.0 원문 전사입니다. | SpaceXAI (xAI) |
| Qwen LiveTranslate | Qwen3.8은 전용 실시간 번역 모델입니다. **Qwen Audio 4 Live**와 Qwen Audio 3.1 Realtime Plus/Flash는 번역 지시를 받는 풀듀플렉스 음성 대화 모델입니다. **Qwen Audio 4 ASR Streaming**은 153개 언어 실시간 전사와 Apple 번역 연동을 지원합니다. | Alibaba Cloud 싱가포르 API 키; Qwen3.8만 워크스페이스 ID 필요 |
| Soniox | 60개 이상 언어를 지원하는 **`stt-rt-v6`** 실시간 전사 및 문장 중 실시간 단방향 번역. | Soniox |
| Mistral Voxtral | 500ms 미만의 저지연 **`voxtral-mini-transcribe-realtime-3-1`**(Public Preview, 46개 언어) 실시간 원문 전사와 Apple / Hy-MT 번역 연동. | Mistral AI |

설정 > 일반의 Qwen 오디오 파일 전사는 공개 HTTPS 오디오 URL을 대상으로 **Qwen Audio 4 ASR**(동기, 최대 5분, 153개 언어)과 Qwen Audio 3.1 ASR Flash Filetrans(비동기, 최대 12시간/2GB)를 지원합니다. 번역 음성 출력에서는 **Qwen Audio 4 TTS**(138개 언어)를 선택할 수 있습니다. QwenCloud가 URL의 오디오를 가져오며, 로컬 오디오 파일은 업로드하지 않습니다.

Grok STT를 사용할 수 있습니다. 최초 선택은 원문 전사이며 본인의 xAI API 키를 사용합니다. 설정, 언어 처리와 검증 범위는 [Grok STT 참고](docs/grok-stt.md)를 확인하세요.

Nari STT는 선택형 엔진입니다. Nari 최초 선택은 원문 전사로 시작하고, 원문 언어가 사용 가능할 때 Apple Translation으로 번역할 수 있습니다. Nari의 현재 GA STT 모델 ID는 qwen3-asr-fast와 qwen3-asr이며, 가용성·사용량 제한·유료 크레딧 조건은 Nari 제공자 문서와 계정 상태를 따릅니다. 자세한 내용은 [docs/nari-stt.md](docs/nari-stt.md)에 요약했습니다.

Nari는 한국어를 포함한 입력 언어 직접 선택과 음성 언어 자동 감지를 지원합니다.

Nari를 새로 선택하면 크레딧이 필요한 GA Fast 모델을 사용합니다. 저장된 Free Public Beta 모델 선택은 보존하고 시작을 차단하며, 유료 모델로 자동 전환하지 않습니다. 설정 > 일반에서 과금 안내를 확인한 뒤 GA 모델을 직접 선택하면 Nari STT를 다시 시작할 수 있습니다.

## 플로팅 자막

플로팅 자막은 화면 위에 원문과 번역을 표시하며 **다크 글래스**(기본), **시네마 다크**, **투명** 배경 스타일을 선택할 수 있습니다. 자막이 없으면 아무것도 표시하지 않으며, 표시된 자막 위에 마우스를 올리거나 `⌘⌥H`를 누르거나 **오버레이 컨트롤 항상 표시**를 켜면 일시정지/재개, 최신 자막 복사(`⌘⌥K`), 표시 모드 전환, `A-`/`A+` 크기 조절, 배경 전환(`⌘⌥B`), 닫기를 키보드로 조작할 수 있는 미니 HUD가 나타납니다. 조작은 설정·메인 화면·메뉴바에서도 가능하며, 드래그 없이 창 위치 프리셋 5종·4방향 이동 버튼·`⌘⌥` 방향키·`⌘⌥0` 위치 초기화로 이동하고 ⌘⇧C로 자막을 표시하거나 숨깁니다.

기본·영화·강의·고대비·밝은 화면용의 5개 글자 스타일과 글꼴 4종, 굵기·줄 간격·그림자/윤곽선·글자 색상·정렬·줄 수·번역 우선 배치를 제공합니다. 밝은/어두운 예시 화면에서 실제 18–72pt 크기로 미리 볼 수 있고, 녹음 없이 샘플 자막을 띄울 수 있습니다. 가로 폭과 항상 위 표시는 설정에서 조절하며, 기존 외형 및 배경 설정을 그대로 불러옵니다.

## Microsoft MAI 오디오

Azure MAI에서 **MAI-Transcribe-2-Streaming**을 선택하면 중간 원문 자막을 표시합니다. API 키 설정에 Microsoft Foundry 리소스 엔드포인트(`https://<resource>.services.ai.azure.com`), 해당 리소스 키와 배포 이름을 입력하세요. 오디오는 3초마다, 일시정지·중지 시 확정하고 확정 텍스트는 Apple로 번역합니다. 5초 REST 구간 **MAI-Transcribe-2**와 **MAI-Transcribe-2.5**(Public Preview, 65개 언어)도 선택할 수 있습니다.

번역 음성 출력에서 **MAI-Voice-2.1** 또는 **MAI-Voice-2.1-Flash**를 선택하고 **OpenRouter** 키를 저장하세요. 번역 언어와 제공자의 음성 목록에 맞는 음성을 사용합니다. 한국어를 지원하며 일본어는 현재 지원하지 않습니다. 음성 생성에는 번역 텍스트만 전송하며 제공자 사용료는 별도입니다. [설정 안내](docs/microsoft-mai-audio.md).

Microsoft MAI 모델은 사용자 개인 키(Azure Speech / Microsoft Foundry / OpenRouter)로 호출하는 비공개 상업용 클라우드 API이며, 개인용 MAI Labs 웹 체험판과 무관합니다. Public Preview 모델(`MAI-Transcribe-2.5`, `MAI-Transcribe-2-Streaming`)은 Azure Preview 약관상 SLA가 제공되지 않습니다. 전체 라이선스 및 약관은 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)에 정리되어 있습니다.

Azure 캡처를 중지하면 제한 시간 안에서 마지막 확정 번역을 기다립니다. 빈 Azure 최종 결과는 메인 화면과 플로팅 자막의 임시 텍스트를 지웁니다.

## API 키

API 키 화면은 **OpenAI**, **Gemini**, **Meta**, **Azure**, **Nari**, **SpaceXAI (xAI)** · **Alibaba Cloud (Qwen)** · **Soniox** · **Mistral AI** · **OpenRouter** · **TypeSafe (Jev)**를 하나의 서비스 목록에서 관리합니다. 각 행은 설정/준비 상태, 서비스 아이콘, 키 발급 콘솔 링크, 그리고 설정된 키가 서비스 권한 검증을 의미하지 않는다는 정보 팝오버를 보여 줍니다.

키는 macOS Keychain에 저장됩니다. AirTranslate는 계정 시스템, 개발자 운영 중계 서버, 하드코딩된 제공자 키를 포함하지 않습니다.

Gemini 키는 Gemini Live와 선택형 Gemini 번역 음성 출력에서 함께 사용합니다. Gemini TTS를 선택해도 실제 계정 권한, 과금, 품질, 지연 검증을 의미하지 않습니다.

## 개인정보

- Cohere 모델은 요청할 때만 다운로드하며, 오디오와 전사 텍스트는 Mac에서 처리합니다.
- EmbeddingGemma 2 파일 전사는 요청 시에만 모델을 다운로드하고 음원·전사 결과를 업로드하지 않은 채 기기에서 처리합니다.
- Apple 기본 모드는 macOS 프레임워크와 Apple 언어 자산을 사용합니다.
- GPT, Gemini, Meta, Azure, Nari, Grok, Qwen, Soniox, Mistral 모드는 선택한 기능에 필요한 오디오나 텍스트만 사용자의 키로 해당 제공자에게 직접 보냅니다. Gemini TTS는 사용자가 Gemini 음성 모델을 선택한 뒤 안정된 번역 텍스트만 전송합니다.
- 저장된 기록은 파일 저장을 켰을 때만 사용자 Mac의 일반 텍스트 파일로 남습니다.
- 보관함에서 제목을 검색해 기록을 편집하거나 Markdown 또는 일반 텍스트로 내보낼 수 있습니다. 편집 중 다른 앱에서 파일을 변경하면 초안이 유지됩니다. 최신 파일을 불러오려면 편집 내용을 복사한 뒤 기록을 다시 선택하세요.
- 더 긴 제공자 및 저장 안내는 [Release/PRIVACY-NOTICE.md](Release/PRIVACY-NOTICE.md)를 참고하세요.

## 요구 사항

- macOS 26.0 이상
- 선택형 EmbeddingGemma 2 파일 전사: Apple Silicon·macOS 27 이상
- 소스 빌드용 Swift 6.4 이상
- 시스템 오디오 캡처를 지원하는 Mac
- Apple Speech와 Apple Translation 프레임워크 사용 가능 환경
- 선택 사항: OpenAI, Gemini, Meta, Azure Speech, Nari, xAI, Alibaba Cloud, Soniox 또는 Mistral AI 제공자 키

## 문서

- [시작 안내](docs/GETTING-STARTED.md)
- [개발 안내](docs/DEVELOPMENT.md)
- [OpenAI 실시간 안내](docs/openai-realtime.md)
- [Hy-MT 로컬 번역 (Hy-MT3 1.8B / 7B, Hy-MT2 1.8B)](docs/hymt-local-translation.md)
- [Soniox 실시간 전사 및 번역](docs/soniox-stt-translation.md)
- [Mistral Voxtral 실시간 전사](docs/mistral-voxtral-stt.md)
- [Nari STT 참고](docs/nari-stt.md)
- [EmbeddingGemma 2 방법과 파일 전사](docs/embeddinggemma-transcription.md)
- [변경 이력](CHANGELOG.md)
- [버전 이력](Release/VERSION-HISTORY.md)

<details>
<summary>소스에서 빌드</summary>

```bash
./script/build_and_run.sh
./script/build_and_run.sh --verify
swift test
```

더 많은 명령은 [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md)에 있습니다.

</details>

## 기여

사용자에게 보이는 릴리즈 이력은 [CHANGELOG.md](CHANGELOG.md)에 보관합니다. README는 과거 릴리즈 노트를 반복하기보다 현재 제품, 다운로드 경로, 제공자 경계를 설명합니다.

## 라이선스

AirTranslate는 [Apache License 2.0](LICENSE)로 공개됩니다. 저작권 표기는 [NOTICE](NOTICE)에 있습니다.

| 구분 | 모델 / 구성 요소 | 라이선스 및 이용 조건 |
| --- | --- | --- |
| **앱 및 포함 오픈소스** | AirTranslate, `llama.cpp` b12317, `FluidAudio` / `eg2-transcribe` 수정 코드 | Apache-2.0 / MIT (`Contents/Resources/ThirdParty` 포함) |
| **선택 설치 온디바이스 모델** | `Hy-MT2/3`, `Cohere Transcribe 2.0`, `KoASR Nano 450M`(상업용 안전), `EmbeddingGemma 2` | Apache-2.0 (EmbeddingGemma 2는 Google [Gemma 금지 사용 정책](https://ai.google.dev/gemma/prohibited_use_policy) 준수 필요; 요청 시 다운로드, 앱 미포함) |
| **선택형 클라우드 API (BYOK)** | **Microsoft MAI**(Azure Speech / Foundry / OpenRouter — 개인용 MAI Labs 체험판 아님, Preview 무 SLA), OpenAI, Google Gemini, Meta, Nari, xAI, Alibaba Cloud Qwen(Qwen-Audio-4 포함), Soniox, Mistral, TypeSafe Jev | 비공개 상업용 API, 사용자 개인 키 직접 호출(가중치·공용 키 미포함) |

**책임 소재 및 면책:** AirTranslate의 [Apache-2.0](LICENSE) 라이선스(제7조 보증 부인·제8조 책임 제한 포함)는 **AirTranslate 클라이언트 코드에만 적용**됩니다. 개인 키(BYOK) 클라우드 API를 연결하거나 선택형 온디바이스 모델을 내려받아 사용할 때의 상업·비상업 적격성 확인, 제공자 약관 및 금지 사용 정책 준수, 화자 동의 확보, API 과금 및 법적 책임은 **사용자 또는 도입 조직**에 있습니다. 본 안내는 정보 제공 목적이며 법률 자문이 아닙니다.

[모델과 오픈소스 출처](THIRD_PARTY_NOTICES.md)에서 앱에 포함된 llama.cpp, FluidAudio·eg2-transcribe 수정 코드, 선택 설치 온디바이스 모델(Hy-MT·Cohere·KoASR·EmbeddingGemma 및 Gemma 금지 사용 정책)과 함께 **모든 클라우드 제공자(Microsoft MAI 상업용 API·OpenAI·Google Gemini·Meta·Nari·xAI·Alibaba Cloud Qwen·Soniox·Mistral AI·TypeSafe Jev)의 라이선스·약관 표**를 확인할 수 있습니다. 클라우드 모델 가중치는 앱에 포함되지 않습니다. 검증에만 사용한 Whisper base.en과 도구도 따로 표시했습니다.

AirTranslate는 독립 오픈소스 프로젝트이며 Apple, OpenAI, Google, Meta, Microsoft, Nari, SpaceXAI(xAI), Alibaba Cloud, Soniox 또는 Mistral AI와 제휴한 프로젝트가 아닙니다.
