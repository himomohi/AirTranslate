# 로컬 Hy-MT 번역 (Hy-MT2 / Hy-MT3)

1. 메인 창의 모드 목록 또는 설정 → 일반에서 **Hy-MT2** 로컬 번역 모드를 선택합니다.
2. 사용할 로컬 GGUF 모델을 다운로드합니다. 설치 전 필요한 최소 여유 공간을 확인하며, 다운로드 중 취소할 수 있습니다.
3. 모델 준비가 끝나면 같은 화면의 **로컬 번역 확인**에서 선택한 언어쌍으로 문장을 번역할 수 있습니다.
4. PC 소리 또는 마이크 캡처를 시작하면 Apple 음성 인식 결과를 로컬 Hy-MT 모델이 번역합니다. Apple 음성 인식팩과 캡처 권한은 기존 흐름대로 필요합니다. Apple 번역 언어팩은 요구하지 않습니다.
5. 제품명·약어가 많은 영상은 **이름·전문 용어**에 정확한 표기를 한 줄에 하나씩 등록할 수 있습니다(최대 32개, 각 80자). 용어와 앞선 완료 자막 최대 두 개를 번역 문맥으로 사용합니다. 용어는 캡처를 중지한 상태에서 변경합니다.

번역은 앱 안에서 실행하며 API 키·서버 주소·외부 런타임 설치가 필요하지 않습니다. 이 옵션은 원문과 번역을 외부로 보내지 않습니다. 모델 다운로드만 Hugging Face에 연결합니다. 별도로 활성화한 Jev 후보 선택이나 외부 음성 합성 서비스의 데이터 처리는 해당 옵션의 설정을 따릅니다. 기존 기본 모드는 유지됩니다.

## 지원 모델 (모두 Apache-2.0, `hunyuan-dense`)

| 모델 | 저장소 / 고정 Revision | 파일 | 크기 (바이트) | 최소 여유 공간 | 저장 경로 | 프롬프트 형식 | 지원 언어 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **Hy-MT2 1.8B** (기본, 호환 유지) | `tencent/Hy-MT2-1.8B-GGUF` @ `a0c709d9fac510f2c807aa3af52872340dc37a4a` | `Hy-MT2-1.8B-Q4_K_M.gguf` | `1,133,080,448` (1.13 GB) | 2.5 GB (`2,500,000,000`) | `AirTranslate/Models/HyMT2/<rev>` | `<｜hy_begin▁of▁sentence｜><｜hy_User｜>{{ content }}<｜hy_Assistant｜>` | 38 |
| **Hy-MT3 1.8B** | `tencent/Hy-MT3-1.8B-GGUF` @ `02969629feae5b30a9c084179517a5de188f8862` | `Hy-MT3-1.8B-Q4_K_M.gguf` | `1,348,432,160` (1.35 GB) | 2.8 GB (`2,800,000,000`) | `AirTranslate/Models/HyMT3-1.8B/<rev>` | `<｜hy_begin▁of▁sentence｜><｜hy_User｜>{{ content }}<｜hy_Assistant｜>` | 102 |
| **Hy-MT3 7B** | `tencent/Hy-MT3-7B-GGUF` @ `4447cb3fa166b0a9b7219fe942a7fa979ac46423` | `Hy-MT3-7B-Q4_K_M.gguf` | `5,145,531,232` (5.15 GB) | 7.0 GB (`7,000,000,000`) | `AirTranslate/Models/HyMT3-7B/<rev>` | `<|startoftext|>{{ content }}<|extra_0|>` | 102 |

고정 SHA-256 검증값:

- **Hy-MT2 1.8B**: `dc5f44fcf1fa496ee7ad725982c0c8c553a4de00259b53af84c4b89fb0c06699`
- **Hy-MT3 1.8B**: `bae6e591103654ff43ef0de7d1492f6e6df1f955505f6bb2cc52e86fc399a942`
- **Hy-MT3 7B**: `e08a5098918c6615e1a84fbe714637237bfdc832e17761bdde4bb65878eb17c9`

앱은 모델별 고정 revision의 파일 크기와 SHA-256을 검사한 뒤 사용자 Application Support 아래 전용 폴더에 설치합니다. 삭제 버튼은 해당 모델의 설치 폴더만 제거하며, 나중에 다시 다운로드할 수 있습니다. 30B MoE 모델과 특수 STQ 양자화는 이번 옵션에 포함하지 않습니다.

## 런타임 및 보안

llama.cpp b12317은 앱 번들에 포함되며, `hunyuan-dense` 아키텍처가 등록되어 있습니다. `HyMTTranslationService`는 현재 로드된 `HyMTLocalModel`을 추적하며, 다른 모델이 요청되면 직렬 큐(`llamaQueue`)에서 기존 리소스를 안전하게 해제한 뒤 새 모델을 로드합니다.

프롬프트 토큰 인젝션을 방지하기 위해 시작·종료 역할 토큰(`openingTokens`, `closingTokens`)만 `parseSpecial: true`로 토크나이즈하고, 용어·문맥·원문이 포함된 `promptContent`는 `parseSpecial: false`로 토크나이즈합니다. 용어 등록 시 `<｜`, `<|`, `|>` 포함 문자열은 제외합니다. Hy-MT3 7B의 종료 토큰(`<|eos|>`)을 포함한 모든 모델의 EOG 토큰은 `llama_vocab_is_eog`로 감지합니다.

기본 번역은 같은 입력에서 결과가 흔들리지 않도록 결정적 디코딩을 사용합니다. 첫 번역에는 모델 로딩 시간이 추가됩니다. Hy-MT3 7B는 파일 크기와 메모리 요구량이 크므로 16 GB 이상 RAM이 있는 Mac을 권장합니다. 처리 속도와 메모리 사용량은 Mac과 입력에 따라 달라지며, 클라우드 엔진과 동일한 지연이나 정확도를 보장하지 않습니다.

**중지**를 누르면 새 음성 입력을 닫고 화면에 도착한 마지막 원문과 대기 중인 번역을 최대 25초 동안 마무리합니다. 완료된 번역만 저장하며, 시간 초과·오류·앱 종료로 끝내지 못한 번역 조각은 저장하지 않습니다. 취소는 현재 native 연산 구간이 끝난 뒤 반영될 수 있습니다.

용어 등록은 Apple 음성 인식 원문을 바꾸지 않습니다. 등록된 용어 중 대문자 약어를 포함하는 이름은 영어 인식 결과의 발음 형태가 일치할 때 **번역 입력에서만** 정확한 표기로 정리합니다. 문장 부호를 넘는 치환과 여러 등록 용어에 동시에 해당하는 치환은 하지 않습니다. 해당 영상과 관련된 용어만 등록하고 결과를 확인하세요. 용어를 비워 두면 이 표기 정리를 적용하지 않습니다.

지원 언어 선택은 AirTranslate의 기존 목록을 사용합니다. 긴 단일 입력이 모델의 문맥 또는 출력 한도를 넘으면 오류를 표시합니다. 설정의 문장 확인은 실제 음성 인식 정확도·오디오 캡처 권한 검증과 구분됩니다.

> **검증 범위 메모:** 단위 테스트는 고정 매니페스트, 다운로드 URL, 디스크 용량 검사, 프롬프트 형식(`.hySentence` / `.startOfTextExtra0`) 및 토크나이징 경계를 검증합니다. Hy-MT3 1.8B / 7B 실제 가중치를 다운로드한 온디바이스 추론 테스트는 이 환경에서 실행하지 않았습니다.

공식 근거:

- [Hy-MT2](https://github.com/Tencent-Hunyuan/Hy-MT2) / [Hy-MT2 1.8B GGUF](https://huggingface.co/tencent/Hy-MT2-1.8B-GGUF/tree/a0c709d9fac510f2c807aa3af52872340dc37a4a)
- [Hy-MT3 1.8B GGUF](https://huggingface.co/tencent/Hy-MT3-1.8B-GGUF/tree/02969629feae5b30a9c084179517a5de188f8862)
- [Hy-MT3 7B GGUF](https://huggingface.co/tencent/Hy-MT3-7B-GGUF/tree/4447cb3fa166b0a9b7219fe942a7fa979ac46423)
- [llama.cpp b12317](https://github.com/ggml-org/llama.cpp/releases/tag/b12317)

모델의 Apache-2.0 라이선스와 llama.cpp의 MIT 라이선스는 앱의 `Resources/ThirdParty`에 원문으로 포함됩니다.
