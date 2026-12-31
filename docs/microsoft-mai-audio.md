# Microsoft MAI 오디오 설정

AirTranslate는 상업용 정식(GA) 전사 모델인 **MAI-Transcribe-2**(Azure Speech REST)와 번역 음성 모델 **MAI-Voice-2.1**·**MAI-Voice-2.1-Flash**(OpenRouter)를 선택형 모델로 제공합니다. Public Preview 모델(`MAI-Transcribe-2.5`, `MAI-Transcribe-2-Streaming`)은 제거했습니다.

| 모델 | 선택 위치 | 필요한 설정 |
| --- | --- | --- |
| MAI-Transcribe-2 | 메인 모델 선택 또는 설정 > 일반 > Azure MAI | Azure Speech 리소스 엔드포인트·키 |
| MAI-Voice-2.1 | 번역 음성 모델 | OpenRouter API 키 |
| MAI-Voice-2.1-Flash | 번역 음성 모델 | OpenRouter API 키 |

## 빠른 전사 (REST)

`MAI-Transcribe-2`는 Azure Speech 빠른 전사 엔드포인트(`POST https://<resource>.cognitiveservices.azure.com/speechtotext/transcriptions:transcribe?api-version=2025-10-15`)와 인증(`Ocp-Apim-Subscription-Key`)을 사용합니다. 오디오를 5초 구간으로 전송하고 요청의 `definition.enhancedMode.model` 필드로 `"MAI-Transcribe-2"`를 전달하며, 확정 텍스트는 Apple로 번역합니다.

## 번역 음성

API 키 설정의 **OpenRouter**에서 키를 저장하고, 번역 음성 모델에서 MAI-Voice-2.1 또는 Flash를 선택합니다. 설정 > 출력 > MAI 음성에서 자동 음성을 사용하거나 번역 언어에 맞는 음성을 직접 선택할 수 있습니다. 음성 ID는 제공자의 공개 모델 카탈로그에서 확인하며, 두 모델의 음성 ID를 구분합니다.

한국어를 포함한 23개 언어가 카탈로그에 등록되어 있습니다. 일본어는 현재 음성 목록에 없으며, 해당 언어나 사용할 수 없는 음성을 선택하면 안내를 표시하고 자막을 계속 제공합니다. MAI 전사의 언어 지원과 MAI 음성의 언어 지원은 다릅니다.

번역 음성에는 확정된 번역 텍스트만 전송합니다. 전사와 음성 생성의 사용료는 별도이며, 키 저장이나 모델 선택만으로 계정 권한·잔액·배포 가용성이 확인되는 것은 아닙니다. OpenAI·Gemini·Qwen의 실시간 번역 모드에서는 제공자 자체 음성을 사용합니다.

## 라이선스 및 이용 약관 안내 (License & Terms)

- **비공개 상업용 모델(Proprietary · Closed-Weight):** `MAI-Transcribe-2`, `MAI-Voice-2.1`, `MAI-Voice-2.1-Flash`는 오픈소스가 아니며 AirTranslate는 어떠한 MAI 모델 가중치도 포함·재배포하지 않습니다.
- **MAI Labs 웹 체험판과의 구분:** `microsoft.ai`의 소비자용 **MAI Labs** 웹 체험판은 개인적·비상업적 용도로만 제한됩니다. **AirTranslate는 MAI Labs를 사용하지 않습니다.** 사용자 본인의 키(BYOK)로 상업용 **Azure Speech** API(전사)와 **OpenRouter** API(음성)를 직접 호출합니다.
- **화자 동의 책임:** 타인의 음성을 녹음·전사할 때는 관련 법령에 따른 사전 동의를 확보해야 합니다.
- **책임 소재 및 면책:** AirTranslate의 [Apache-2.0](../LICENSE) 라이선스(제7조 보증 부인·제8조 책임 제한)는 **클라이언트 코드에만 적용**되며 MAI 모델 자체에 대한 사용권을 부여하지 않습니다. 상업·비상업 적격성 확인, API 과금, 화자 동의 및 법적 준수 책임은 개인 키(BYOK)를 연결해 사용하는 최종 사용자 또는 조직에 있으며, 제작자는 제3자 약관 변경·서비스 장애·약관 위반 사용에 대해 책임을 지지 않습니다(법률 자문 아님).

전체 모델 및 오픈소스 라이선스 표는 [THIRD_PARTY_NOTICES.md](../THIRD_PARTY_NOTICES.md)에서 확인할 수 있습니다.

## 공식 안내

- [Microsoft Product Terms](https://www.microsoft.com/licensing/terms)
- [OpenRouter 음성 생성 API](https://openrouter.ai/docs/guides/overview/multimodal/tts)
- [MAI Voice 2.1](https://openrouter.ai/microsoft/mai-voice-2.1)
- [MAI Voice 2.1 Flash](https://openrouter.ai/microsoft/mai-voice-2.1-flash)
