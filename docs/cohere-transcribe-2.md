# Cohere Transcribe 2.0 로컬 전사 (선택형)

AirTranslate의 **메인 모드 선택기(온디바이스)** 또는 **설정 → 일반 → 처리 엔진 → Cohere Transcribe 2.0**에서 무료 오픈소스 **Cohere Transcribe 2.0**을 이 Mac 안에서 직접 실행할 수 있습니다.
별도의 API 키·Python 환경·외부 서버가 필요하지 않으며, macOS 26 이상이 필요합니다. 앱의 초기 처리 엔진은 Apple 온디바이스 모드입니다.

## 모델 선택

| 모델 | 파라미터 | 다운로드 크기 | 디코딩 정밀도 | 최소 여유 공간 | 특징 |
| --- | --- | --- | --- | --- | --- |
| **Cohere Transcribe 2.0 Nano** *(기본)* | 450M | 약 505 MB (`529,794,507` B) | INT8 인코더 + FP16 디코더 (4층 GQA) | 1.5 GB | 가벼운 모델 |
| **Cohere Transcribe 2.0** | 2B | 약 4.1 GB (`4,255,175,806` B) | FP16 인코더 + FP16 디코더 (8층 GQA) | 6.0 GB | 더 큰 모델과 메모리 사용량 |

## 지원 언어 및 옵션

- **14개 지원 언어**: 영어(`en`), 한국어(`ko`), 일본어(`ja`), 중국어 표준(`zh`), 스페인어(`es`), 프랑스어(`fr`), 독일어(`de`), 베트남어(`vi`), 이탈리아어(`it`), 포르투갈어(`pt`), 네덜란드어(`nl`), 폴란드어(`pl`), 그리스어(`el`), 아랍어(`ar`).
- **입력 언어 자동 감지**: 켜면 `<|unklang|>` 슬롯으로 14개 언어 중 발화 언어를 자동 감지합니다. 약 4초 미만의 짧은 발화는 원문 언어를 직접 지정하는 편이 안정적입니다. 실시간 번역 시에는 Apple의 온디바이스 언어 판별(`NaturalLanguage`)로 번역 출발 언어를 결정합니다.
- **전사 스타일**: **깔끔하게 (Clean)**(기본, 간투사·반복 정리) 또는 **발화 그대로 (Verbatim)**(간투사·반복 발화 보존).
- **실시간 번역 또는 원문만 보기**: 실시간 캡처 중에는 무음 경계(0.65초)·최대 12초 청크 단위로 16 kHz 모노 오디오를 로컬 전사하며, Apple 번역 또는 원문 전사 전용 모드를 자유롭게 전환할 수 있습니다.
- **로컬 오디오 파일 전사**: 설정 → 일반(Cohere 설정 내부 또는 **오디오 파일 전사 도구**)에서 최대 60분 / 2 GB의 로컬 오디오 파일을 전사하고 복사·UTF-8 텍스트로 저장할 수 있습니다. 긴 파일은 35초 창(5초 겹침, 토큰 LCS 병합) 또는 일본어·중국어의 경우 20초 무음 경계 청크로 처리합니다.

## 동작 참고 및 개인정보

- 모델 다운로드 버튼 또는 파일 전사를 실행하기 전까지 어떤 모델 파일도 내려받지 않습니다.
- 캡처 중에는 오디오·전사 텍스트를 외부로 전송하지 않으며(Apple 번역 활성 시 기존 Apple 온디바이스 번역 경로만 사용), 모델 다운로드만 Hugging Face에 HTTPS로 요청합니다.
- 첫 모델 로딩 시 Apple Core ML / Neural Engine 컴파일(`e5rt`) 때문에 수십 초 이상 걸릴 수 있으며, 이후 같은 세션에서는 컴파일된 모델을 재사용합니다.
- 고정 revision과 SHA-256 검증:
  - `FluidInference/cohere-transcribe-2.0-nano-coreml` (`q8/`, revision `e662d2c9cf781c4a6303f023d99999e8acfcbe87`)
  - `FluidInference/cohere-transcribe-2.0-coreml` (`f16/`, revision `3e9a4f2e3a86282173b26554533434beae79d29e`)
- 모델과 Core ML 변환 파이프라인(`CohereLabs/cohere-transcribe-2.0-nano`, `CohereLabs/cohere-transcribe-2.0`, `FluidInference/FluidAudio`)은 모두 **Apache 2.0** 라이선스를 따릅니다.

## 참고 링크

- [Cohere Transcribe 2.0 Hugging Face Space](https://huggingface.co/spaces/CohereLabs/cohere-transcribe-2.0)
- [CohereLabs/cohere-transcribe-2.0](https://huggingface.co/CohereLabs/cohere-transcribe-2.0)
- [CohereLabs/cohere-transcribe-2.0-nano](https://huggingface.co/CohereLabs/cohere-transcribe-2.0-nano)
- [FluidInference/cohere-transcribe-2.0-nano-coreml](https://huggingface.co/FluidInference/cohere-transcribe-2.0-nano-coreml)
- [FluidInference/cohere-transcribe-2.0-coreml](https://huggingface.co/FluidInference/cohere-transcribe-2.0-coreml)
