# 모드 툴팁 설명·요금 근거

공식 문서 확인일: **2026-12-24** (기존 항목은 각 행 기준일 유지). 금액은 USD이며, 각 행은 실제 앱에서 사용하는 전송 방식과 세부 모델을 기준으로 한다. 요금은 확인일의 스냅샷이며 계정별 크레딧·무료 한도·세금·추가 옵션은 포함하지 않는다.

| 목록 항목·모델 | 툴팁 요금 | 공식 근거·조건 |
| --- | --- | --- |
| Apple 기본 모드 | 무료 · API 사용료 없음 | 기기 내 SpeechAnalyzer·Translation 사용. [Apple SpeechAnalyzer 설명](https://developer.apple.com/videos/play/wwdc2025/277/) |
| OpenAI 음성 → 번역 · `gpt-realtime-translate` | US$0.034/분 | [OpenAI 모델 문서](https://developers.openai.com/api/docs/models/gpt-realtime-translate)의 오디오 길이 기준 요금. 앱 로컬 음성 끄기는 스피커 음소거만 수행하며 서버 과금을 끄지 않음 |
| OpenAI 음성 → 원문 전사 · `gpt-live-transcribe` | US$0.017/분 | [OpenAI 모델 문서](https://developers.openai.com/api/docs/models/gpt-live-transcribe)의 오디오 길이 기준 요금 (`turn_detection: null`, `delay` 지원) |
| OpenAI 음성 → 원문 전사 · `gpt-transcribe` | US$0.0045/분 | [OpenAI 모델 문서](https://developers.openai.com/api/docs/models/gpt-transcribe)의 오디오 길이 기준 요금 (`semantic_vad` / `server_vad` 지원) |
| OpenAI 텍스트 번역 · `gpt-6-luna` (`/v1/responses`) | 입력 US$0.10 / 출력 US$0.50 / 캐시 US$0.01 (100만 토큰) | 기본 텍스트 번역 경로(`reasoning.effort: "none"`). [상세 프로토콜 노트](openai-realtime.md) |
| Gemini · `gemini-4-live-translate` | 유료 약 US$0.0368/분 · 토큰 기준 | [Google 요금표](https://ai.google.dev/gemini-api/docs/pricing): 오디오 입력 US$3.50/100만 토큰, 출력 US$21/100만 토큰. 공식 분당 추정치이며 실제 입력·출력 길이에 따라 달라짐 (`gemini-3.5-live-translate-preview`와 동일 요금) |
| Gemini · `gemini-transcribe-live-1` | 유료 약 US$0.0064/분 · 토큰 기준 | [Google 요금표](https://ai.google.dev/gemini-api/docs/pricing): 오디오 입력 US$2.50/100만 토큰, 텍스트 출력 US$15/100만 토큰. 입력 25토큰/초·출력 약175토큰/분 가정의 공식 추정치 (2026-12-11 확인) |
| Meta · `muse-voice-transcribe-1.0` | US$0.18/시간 | [Meta 모델 문서](https://dev.meta.ai/models/muse-voice-transcribe), [개요](https://dev.meta.ai/docs/overview). 화자 구분을 지원하는 실시간 전사 모델 |
| Azure · `MAI-Transcribe-2` | US$0.10/시간 · 할인 ~2026-12-31 | [Microsoft 모델 요금](https://microsoft.ai/models/mai-transcribe-2/), [Azure Speech 요금 조건](https://azure.microsoft.com/en-us/pricing/details/speech/). Preview 할인은 2026-12-31까지, 오디오 초 단위 청구. 앱은 5초 구간으로 전송 |
| Azure · `MAI-Transcribe-2.5` | 사용량 기준 · Azure Speech 요금 확인 | Public Preview · 65개 언어. 앱은 Fast REST 5초 구간으로 전송. [상세 안내](microsoft-mai-audio.md) |
| Azure · `MAI-Transcribe-2-Streaming` | US$0.54/시간 · 도입 요금 ~2026-12-31 | [Microsoft 공식 출시 안내](https://microsoft.ai/news/our-first-streaming-transcription-model/). 2026-10-02 확인; Foundry 스트리밍 전사이며 기존 REST 전사와 별도 모델 |
| Hy-MT 로컬 · `Hy-MT2-1.8B-Q4_K_M`, `Hy-MT3-1.8B-Q4_K_M`, `Hy-MT3-7B-Q4_K_M` | 기기 내 실행 · API 사용료 없음 | Hugging Face 고정 리비전 GGUF 다운로드 후 로컬 llama.cpp 실행. [상세 안내](hymt-local-translation.md) |
| Nari · `qwen3-asr` | US$0.06/시간 | [Nari 공식 요금](https://narilabs.com/pricing/), [STT 설명](https://narilabs.com/product/stt/). Standard 입력 오디오 길이 기준 |
| Nari · `qwen3-asr-fast` | US$0.12/시간 | [Nari 공식 요금](https://narilabs.com/pricing/). Fast 입력 오디오 길이 기준 |
| Nari · `qwen3-asr:free`, `qwen3-asr-fast:free` | 사용 불가 · GA 모델 선택 필요 | [Nari GA 공지](https://narilabs.com/blog/nari-model-apis-general-availability/): 무료 베타는 2026-09-16 23:59 PT 종료. US$0로 안내하지 않음 |
| Grok · `grok-voice-transcribe-2.0` | US$0.20/시간 | [xAI 요금표](https://docs.x.ai/developers/pricing), [Grok Voice Transcribe 2.0 공지](https://x.ai/news/grok-voice-transcribe-2). 앱의 WebSocket 스트리밍 요금이며 REST 일괄 전사 US$0.10/시간과 구분 |
| Qwen · `qwen3.8-livetranslate-flash-realtime` | 입력 $0.189/시간 + 번역문 $20/100만 토큰 · 음성 출력 추가 $1.35/시간 | [Alibaba Cloud 공식 모델·가격](https://www.alibabacloud.com/help/en/model-studio/qwen3-8-livetranslate-flash-realtime), 싱가포르 기준. 입력 7토큰/초, 음성 출력 12.5토큰/초. 원문 전사는 무료. [계산·설정 안내](qwen-livetranslate.md) |
| Qwen · `qwen-audio-4-live` | 활성 $0.00065/초(약 US$0.039/분) · 대기 $0.000325/초 | 싱가포르 `/api-ws/v1/live` 풀듀플렉스 음성 모델. 워크스페이스 ID 불필요. 2026-12-31 확인. [공식 요금표](https://docs.qwencloud.com/developer-guides/getting-started/model-prices) |
| Qwen · `qwen-audio-4-asr-streaming` | $0.00005/초(US$0.003/분 · US$0.18/시간) | 싱가포르 `/api-ws/v1/inference` 153개 언어 실시간 전사. 출력 별도 과금 없음. 2026-12-31 확인. [공식 요금표](https://docs.qwencloud.com/developer-guides/getting-started/model-prices) |
| Qwen · `qwen-audio-4-asr` | $0.00003/초 | 싱가포르 동기 파일 전사(최대 5분, 153개 언어). 출력 별도 과금 없음. 2026-12-31 확인. [공식 요금표](https://docs.qwencloud.com/developer-guides/getting-started/model-prices) |
| Qwen · `qwen-audio-4-tts` | $0.20 / 10,000자 | 싱가포르 번역 음성 출력(138개 언어, SSE 스트리밍 24 kHz PCM). 2026-12-31 확인. [공식 요금표](https://docs.qwencloud.com/developer-guides/getting-started/model-prices) |
| Qwen · `qwen-audio-3.1-realtime-plus` | 사용량 기준 · 현재 요금 확인 | [QwenCloud 모델 안내](https://www.qwencloud.com/models/qwen-audio-3.1-realtime-plus). 현재 싱가포르 계정의 요금·한도는 Model Studio에서 확인한다. |
| Qwen · `qwen-audio-3.1-realtime-flash` | 사용량 기준 · 현재 요금 확인 | `qwen-audio-3.1-realtime-plus`와 동일 WebSocket 프로토콜, 워크스페이스 ID 불필요. 현재 싱가포르 요금·한도는 Model Studio에서 확인한다. [상세 안내](qwen-livetranslate.md) |
| Qwen · `qwen-audio-3.1-asr-flash-filetrans` | 사용량 기준 · 현재 요금 확인 | [QwenCloud 모델 안내](https://www.qwencloud.com/models/qwen-audio-3.1-asr-flash-filetrans). 비동기 공개 URL 전사이며 현재 계정의 요금·한도는 Model Studio에서 확인한다. |
| Soniox · `stt-rt-v6` | 토큰 기준 · 전사 약 US$0.12/시간 | 단일 WebSocket 실시간 전사 및 선택적 단방향 번역(번역 출력 토큰 별도). 2026-12-24 확인; 최신 요금은 [soniox.com/pricing](https://soniox.com/pricing) 확인. [상세 안내](soniox-stt-translation.md) |
| Mistral · `voxtral-mini-transcribe-realtime-3-1` | US$0.008/분 | Public Preview · 46개 언어·방언 실시간 스트리밍 전사(`€0.0068/min`). 2026-12-24 확인. [상세 안내](mistral-voxtral-stt.md) |

Gemini 무료 티어는 별도로 존재한다. 툴팁은 유료 요금의 분당 추정치임을 표시하며 모든 계정에 정액 요금을 약속하지 않는다. Azure 할인 종료 후 요금은 새 공식 요금 확인 전 추정하지 않는다.

## OpenAI 음성 통합

목록과 일반 설정에는 OpenAI 제공자 하나만 표시한다. 콘솔·일반/출력 설정의 동일한 출력 아이콘으로 번역과 원문 전사를 선택한다. 번역은 `gpt-realtime-translate`(분당 US$0.034), 원문 전사는 `gpt-live-transcribe`(분당 US$0.017) 또는 `gpt-transcribe`(분당 US$0.0045)를 선택할 수 있다. 정보 아이콘에는 현재 모델과 그 요금, OpenAI가 비활성이면 다시 선택할 마지막 출력의 모델과 요금을 표시한다.

기존 저장값 `gpt-realtime-whisper`는 복원 시 `gpt-live-transcribe`로 자동 이전한다. 노이즈 제거(`auto`/`near_field`/`far_field`/`off`), 강도, 지연(`delay`), 발화 종료 감지(`semantic_vad`/`server_vad`), 맥락 프롬프트·핵심 용어, 언어 자동 감지, 원문 자막 포함 여부는 설정에서 바로 관리하며 앱 재시작 후에도 유지한다.

마지막 출력은 저장해 다른 제공자로 이동하거나 앱을 다시 열어도 복원한다. OpenAI 내부의 전사/번역 왕복은 번역 대상 언어·번역 음성 출력 선호·플로팅 자막 형식을 보존한다. 전사 중에는 번역 음성을 끄고 원문 자막만 표시한다. 시작·실행·일시정지 중에는 출력 전환을 차단한다. 다른 제공자에서 OpenAI 번역으로 처음 진입할 때의 기존 기본값은 유지한다.

## Jev 후보 선택 (1.16.0+)

Jev는 기본값이 꺼진 선택적 TypeSafe API 기능이다. Apple 확정 전사 후보와 최근 전사 문맥을 보내며 별도 API 사용량이 발생한다. 이 문서는 수치 요금을 확정하지 않는다. 활성화 전에 사용자의 TypeSafe 계정에서 요금·크레딧·한도를 확인해야 한다. 요청당 최대 1.2초 응답 대기가 추가되며 불확실·실패·시간 초과 시 원문을 유지한다. [설정과 데이터 처리](apple-translation-options.md).
