# Mistral Voxtral Mini Transcribe Realtime 3.1

Mistral AI의 `voxtral-mini-transcribe-realtime-3-1`(**Public Preview**)으로
마이크나 Mac에서 재생되는 음성을 500ms 미만 지연의 실시간 원문 자막으로 바꾸는
전사 프로바이더 슬라이스다. 46개 언어·방언을 지원하며 공식 모델 카드 기준
입력 오디오 **분당 $0.008**(€0.0068/분)이다.

## 설정

1. [Mistral 콘솔](https://console.mistral.ai/)에서 API 키를 발급한다.
2. 앱에 UI가 연결된 뒤 설정 → API 키에서 Mistral AI 키를 저장한다.
   - Keychain 서비스: `AirTranslate.Mistral`
   - Keychain 계정: `MISTRAL_API_KEY`
   - 키 저장 상태 확인은 값을 읽지 않으며(`kSecUseAuthenticationUISkip`), 실제 조회는 비대화형 `LAContext`와 `APIKeyStoreCache`를 사용한다.
3. 원문 전사만 수행하며, 번역은 기존 Apple 또는 Hy-MT 번역 흐름과 결합된다.

## WebSocket 프로토콜

- 엔드포인트: `wss://api.mistral.ai/v1/audio/transcriptions/realtime?model=voxtral-mini-transcribe-realtime-3-1`
- 인증: HTTP 헤더 `Authorization: Bearer <key>`만 사용한다(쿼리 문자열에 키를 넣지 않는다).
- 핸드셰이크 순서:
  1. 서버의 `session.created` 수신을 기다린다.
  2. 클라이언트가 중첩 `session` 객체로 `session.update`를 전송한다.
     ```json
     {
       "type": "session.update",
       "session": {
         "audio_format": {
           "encoding": "pcm_s16le",
           "sample_rate": 16000
         },
         "target_streaming_delay_ms": 480,
         "language": "en"
       }
     }
     ```
     - 자동 감지 시 `language` 필드는 생략한다.
     - `target_streaming_delay_ms`는 80~1200ms 사이의 80의 배수 또는 2400ms만 허용한다(기본 `480`ms).
     - AirTranslate 캡처 입력(16 kHz 모노 PCM16)에 맞춰 `sample_rate`는 `16000`을 기본으로 보내며 스키마 검증은 `16000`·`24000`을 허용한다.
  3. 서버의 `session.updated` 응답 이후에만 오디오 프레임을 전송한다.
- 오디오 전송: `{"type":"input_audio.append","audio":"<base64>"}` (100ms / 3,200 bytes PCM16 LE 모노).
- 선택형 즉시 플러시: `{"type":"input_audio.flush_now"}` → 서버 `transcription.flush_done` 응답(스트림 유지). 세그먼트 종료용 `input_audio.flush`도 공식 SDK에 존재한다.
- 종료 드레인: 남은 꼬리 PCM을 보낸 뒤 `{"type":"input_audio.end"}`를 전송하고 `transcription.done` 수신과 비동기 콜백 완료를 기다린다.
- 서버 이벤트:
  - `transcription.language`: 감지 언어 필드는 `audio_language`다(`language` 아님).
  - `transcription.text.delta`: 원문 조각을 순서대로 전부 누적한다. 첫 글자가 보이면 바로 전달하고 이후 50ms 안에 들어온 부분 자막은 가장 최근 상태로 합친다. 입력이 끊겨도 마지막 가설을 전달한다.
  - `transcription.done`: 최종 텍스트(`text`)를 같은 `itemID`의 `isFinal: true` 업데이트로 교체해 중복을 방지한다.
  - `error`: `error.code`(정수)만 안전하게 매핑하고, `error.message`는 원문·토큰 노출을 막기 위해 버린다.
  - `turn.*`, `transcription.segment` 등 미래/부가 이벤트는 안전하게 무시한다.

## 보안과 개인정보

- `URLSessionConfiguration.ephemeral`을 사용하며 캐시·쿠키·자격 증명 저장소를 비활성화한다.
- `MistralRejectRedirects` 델리게이트로 HTTP 리다이렉트를 거부해 `Authorization` 헤더가 다른 호스트로 전달되지 않도록 한다.
- 로그나 오류 메시지에 API 키, 원문 전사 텍스트, 서버 `error.message`를 포함하지 않는다.
- 세대(generation) 토큰과 `LockConditionWaiters`로 재시작 시 이전 소켓의 지연 이벤트를 차단하고 `itemID`를 네임스페이스화한다.
- 단위 테스트는 프로토콜 직렬화·상태 머신·보안 가드를 검증하며, 실제 계정 인증·과금·인식 품질은 유효한 사용자 키와 실음성으로 별도 확인해야 한다.

[부분 자막 처리, 장시간 벤치마크와 측정 범위](speech-streaming-performance.md)

공식 문서 확인: 2026-12-24.

- [Voxtral Mini Transcribe Realtime 3.1 모델 카드](https://docs.mistral.ai/models/voxtral-mini-transcribe-realtime-3-1)
- [Mistral Realtime Transcription 가이드](https://docs.mistral.ai/capabilities/audio_transcription/realtime_transcription)
- [Mistral Python SDK (공식 와이어 스키마)](https://github.com/mistralai/client-python/tree/main/src/mistralai/extra/realtime)
- [Mistral 콘솔](https://console.mistral.ai/)
