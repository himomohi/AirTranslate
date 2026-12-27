# Cohere Transcribe 2.0 로컬 전사 (선택형)

AirTranslate의 **메인 모드 선택기(온디바이스)** 또는 **설정 → 일반 → 처리 엔진 → Cohere Transcribe 2.0**에서 무료 오픈소스 **Cohere Transcribe 2.0**을 이 Mac 안에서 직접 실행할 수 있습니다.
별도의 API 키·Python 환경·외부 서버가 필요하지 않으며, macOS 26 이상이 필요합니다. 앱의 초기 처리 엔진은 Apple 온디바이스 모드입니다.

## 모델 선택

| 모델 | 파라미터 | 다운로드 크기 | 디코딩 정밀도 | 최소 여유 공간 | 특징 |
| --- | --- | --- | --- | --- | --- |
| **Cohere Transcribe 2.0 Nano** *(기본)* | 450M | 약 505 MB (`529,794,507` B) | INT8 인코더 + FP16 디코더 (4층 GQA) | 1.5 GB | 가벼운 모델 |
| **KoASR Nano 450M** | 450M | 약 455 MB (`454,607,958` B) | Split Cross-KV INT8 인코더/디코더 + FP16 Cross-KV (4층 GQA) | 1.5 GB | 한국어·한영 코드스위칭 특화 (`ko/en/ja/zh/de/fr` 평가) |
| **Cohere Transcribe 2.0** | 2B | 약 4.1 GB (`4,255,175,806` B) | FP16 인코더 + FP16 디코더 (8층 GQA) | 6.0 GB | 더 큰 모델과 메모리 사용량 |

## 지원 언어 및 옵션

- **14개 지원 언어**: 영어(`en`), 한국어(`ko`), 일본어(`ja`), 중국어 표준(`zh`), 스페인어(`es`), 프랑스어(`fr`), 독일어(`de`), 베트남어(`vi`), 이탈리아어(`it`), 포르투갈어(`pt`), 네덜란드어(`nl`), 폴란드어(`pl`), 그리스어(`el`), 아랍어(`ar`). Cohere의 실시간 입력과 파일 전사에서 모두 선택할 수 있습니다. 실시간 번역 가능 여부는 Apple의 언어 쌍 지원에 따릅니다.
- **입력 언어 자동 감지**: 켜면 `<|unklang|>` 슬롯으로 14개 언어 중 발화 언어를 자동 감지합니다. 약 4초 미만의 짧은 발화는 원문 언어를 직접 지정하는 편이 안정적입니다. 실시간 번역 시에는 Apple의 온디바이스 언어 판별(`NaturalLanguage`)로 번역 출발 언어를 결정합니다.
- **전사 스타일**: **깔끔하게 (Clean)**(기본, 간투사·반복 정리) 또는 **발화 그대로 (Verbatim)**(간투사·반복 발화 보존). 파일 전사에서는 선택한 작업에만 적용할 스타일을 별도로 정할 수 있습니다.
- **실시간 자막 표시**: **모델 권장**은 Nano에서 빠른 자막, 2B에서 확정 자막을 사용합니다. **빠른 자막**은 발화가 계속될 때 언어를 지정하면 약 1.5초, 자동 감지에서는 약 4초 분량의 오디오부터 임시 원문을 보여주고 같은 줄을 갱신합니다. **확정 자막만**은 발화 경계에서 바로 확정 결과를 보여줍니다.
- **실시간 번역 또는 원문만 보기**: 무음이 0.65초 이어지거나 청크가 최대 12초에 도달하면 원문을 확정합니다. 기본값에서는 확정된 원문을 Apple 온디바이스 번역에 전달합니다.
- **임시 번역**은 기본적으로 꺼져 있습니다. 실시간 입력 언어를 지정하고 빠른 자막을 사용하면 켤 수 있습니다. 연속된 두 원문에서 일치한 구절을 먼저 번역하고, 뒤에서 인식 결과가 달라지면 해당 미리보기를 지웁니다. 임시 번역은 발화가 끝나면 확정 결과로 바뀝니다. 자동 언어 감지와 확정 자막 전용 모드에서는 사용하지 않습니다. 기록 저장과 음성 출력에는 확정 번역만 전달합니다.
- **로컬 오디오 파일 전사**: 설정 → 일반(Cohere 설정 내부 또는 **오디오 파일 전사 도구**)에서 최대 60분 / 2 GB의 로컬 오디오 파일을 전사하고 복사·UTF-8 텍스트로 저장할 수 있습니다. 긴 파일은 35초 창(5초 겹침, 토큰 LCS 병합) 또는 일본어·중국어의 경우 20초 무음 경계 청크로 처리합니다.

## 동작 참고 및 개인정보

- 모델 다운로드 버튼 또는 파일 전사를 실행하기 전까지 어떤 모델 파일도 내려받지 않습니다.
- 캡처 중에는 오디오·전사 텍스트를 외부로 전송하지 않으며(Apple 번역 활성 시 기존 Apple 온디바이스 번역 경로만 사용), 모델 다운로드만 Hugging Face에 HTTPS로 요청합니다.
- 첫 모델 로딩 시 Apple Core ML / Neural Engine 컴파일(`e5rt`) 때문에 수십 초 이상 걸릴 수 있으며, 이후 같은 세션에서는 컴파일된 모델을 재사용합니다.
- Cohere 원본 모델의 단어 타임스탬프와 강제 정렬을 사용하려면 정렬 헤드가 포함된 변환본이 필요합니다. 현재 고정한 Nano와 2B Core ML 인코더의 출력은 `hidden_states`입니다.
- 고정 revision과 SHA-256 검증:
  - `FluidInference/cohere-transcribe-2.0-nano-coreml` (`q8/`, revision `e662d2c9cf781c4a6303f023d99999e8acfcbe87`)
  - `DictionLabs/koasr-nano-450m-coreml` (`int8` Split Cross-KV, revision `756ff2f3e3d9c7cc71064356d7f67e5cfb89b0e7`, `minpeter/koasr-nano-450m` V5.1.3 변환본)
  - `FluidInference/cohere-transcribe-2.0-coreml` (`f16/`, revision `3e9a4f2e3a86282173b26554533434beae79d29e`)
- 모델과 Core ML 변환 파이프라인(`CohereLabs/cohere-transcribe-2.0-nano`, `CohereLabs/cohere-transcribe-2.0`, `minpeter/koasr-nano-450m`, `DictionLabs/koasr-nano-450m-coreml`, `FluidInference/FluidAudio`)은 모두 **Apache 2.0** 라이선스를 따릅니다.

## 참고 링크

- [Cohere Transcribe 2.0 Hugging Face Space](https://huggingface.co/spaces/CohereLabs/cohere-transcribe-2.0)
- [minpeter/koasr-nano-450m](https://huggingface.co/minpeter/koasr-nano-450m)
- [DictionLabs/koasr-nano-450m-coreml](https://huggingface.co/DictionLabs/koasr-nano-450m-coreml)
- [CohereLabs/cohere-transcribe-2.0](https://huggingface.co/CohereLabs/cohere-transcribe-2.0)
- [CohereLabs/cohere-transcribe-2.0-nano](https://huggingface.co/CohereLabs/cohere-transcribe-2.0-nano)
- [FluidInference/cohere-transcribe-2.0-nano-coreml](https://huggingface.co/FluidInference/cohere-transcribe-2.0-nano-coreml)
- [FluidInference/cohere-transcribe-2.0-coreml](https://huggingface.co/FluidInference/cohere-transcribe-2.0-coreml)
