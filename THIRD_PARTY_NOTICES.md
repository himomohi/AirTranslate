# Model and open source credits · 모델과 오픈소스 출처

AirTranslate is licensed under [Apache-2.0](LICENSE). Third-party components retain their own licenses and notices. The [NOTICE](NOTICE) file accompanies the app. Follow each revision link below to inspect the files the app requests.

AirTranslate는 [Apache-2.0](LICENSE)으로 배포됩니다. 외부 코드와 모델에는 각 원저작자의 라이선스와 고지가 적용됩니다. 앱에 포함되는 코드, 사용자가 직접 받는 모델, 온라인 서비스, 검증에만 쓴 도구를 구분해 정리했습니다.

## Included code · 앱에 포함되는 코드

| Component and source revision | Use in AirTranslate | License |
| --- | --- | --- |
| [ggml-org/llama.cpp and ggml · b12317](https://github.com/ggml-org/llama.cpp/tree/e0949d09b130707b3fa93d2cff616024231cf939) | Hy-MT inference. [Release builds](script/build_static_llama.sh) link the native libraries statically. [SwiftPM development builds](Package.swift) use the upstream XCFramework. | [MIT](Resources/ThirdParty/llama.cpp-LICENSE.txt), © 2023–2026 The ggml authors |
| [FluidInference/FluidAudio · 5ce73147](https://github.com/FluidInference/FluidAudio/tree/5ce731476a5e815c42635ea79e58bf37642fcb5c) | Adapted Cohere configuration, feature extraction and decoding in [CohereTranscribePipeline.swift](Sources/AirTranslate/Services/CohereTranscribePipeline.swift). AirTranslate adds bounded file decoding, live chunking, vDSP processing and cancellation. | [Apache-2.0](https://github.com/FluidInference/FluidAudio/blob/5ce731476a5e815c42635ea79e58bf37642fcb5c/LICENSE) |
| [john-rocky/eg2-transcribe · e9c1c265](https://github.com/john-rocky/eg2-transcribe/tree/e9c1c2653ff2ebe81447394b3cf22e407433dbed) | Adapted the [log-Mel extractor](Sources/AirTranslate/Services/EmbeddingGemmaAudioFeatures.swift) and [Core AI file transcription pipeline](Sources/AirTranslate/Services/EmbeddingGemmaTranscriber.swift). AirTranslate adds windowed decoding, input checks, cancellation and serialized inference. | [Apache-2.0](https://github.com/john-rocky/eg2-transcribe/blob/e9c1c2653ff2ebe81447394b3cf22e407433dbed/LICENSE) |

[Bundle packaging](script/install_notices.sh) copies `LICENSE`, `NOTICE`, and `THIRD_PARTY_NOTICES.md` into `Contents/Resources` and the MIT and Tencent license texts into `Contents/Resources/ThirdParty`.

## Optional model downloads · 사용자가 선택해 받는 모델

The app downloads these weights from Hugging Face on request and verifies the files against pinned manifests. Inference runs on the Mac. The DMG and ZIP contain no copies of these weights.

아래 7종의 모델은 사용자가 다운로드를 선택할 때만 설치됩니다. 각 링크는 앱이 실제로 요청하는 고정 버전입니다. 모델 설치 후에는 Mac에서 추론합니다.

| Model · 모델 | Source and pinned version · 배포처와 고정 버전 | License · 라이선스 |
| --- | --- | --- |
| Hy-MT2 1.8B · GGUF Q4_K_M | [Tencent · Hy-MT2-1.8B-GGUF @ a0c709d9](https://huggingface.co/tencent/Hy-MT2-1.8B-GGUF/tree/a0c709d9fac510f2c807aa3af52872340dc37a4a) | [Apache-2.0](Resources/ThirdParty/Hy-MT2-LICENSE.txt) |
| Hy-MT3 1.8B · GGUF Q4_K_M | [Tencent · Hy-MT3-1.8B-GGUF @ 02969629](https://huggingface.co/tencent/Hy-MT3-1.8B-GGUF/tree/02969629feae5b30a9c084179517a5de188f8862) | [Apache-2.0](Resources/ThirdParty/Hy-MT3-LICENSE.txt) |
| Hy-MT3 7B · GGUF Q4_K_M | [Tencent · Hy-MT3-7B-GGUF @ 4447cb3f](https://huggingface.co/tencent/Hy-MT3-7B-GGUF/tree/4447cb3fa166b0a9b7219fe942a7fa979ac46423) | [Apache-2.0](Resources/ThirdParty/Hy-MT3-LICENSE.txt) |
| Cohere Transcribe 2.0 Nano · 450M | [FluidInference · Core ML q8 @ e662d2c9](https://huggingface.co/FluidInference/cohere-transcribe-2.0-nano-coreml/tree/e662d2c9cf781c4a6303f023d99999e8acfcbe87), converted from [Cohere Labs Nano](https://huggingface.co/CohereLabs/cohere-transcribe-2.0-nano) | Apache-2.0 |
| KoASR Nano 450M · V5.1.3 | [DictionLabs · Core ML int8 @ 756ff2f3](https://huggingface.co/DictionLabs/koasr-nano-450m-coreml/tree/756ff2f3e3d9c7cc71064356d7f67e5cfb89b0e7), converted from [Woonggi Min’s Korean fine-tune](https://huggingface.co/minpeter/koasr-nano-450m) of Cohere Transcribe 2.0 Nano | [Apache-2.0](https://huggingface.co/DictionLabs/koasr-nano-450m-coreml/blob/756ff2f3e3d9c7cc71064356d7f67e5cfb89b0e7/LICENSE) (upstream declares commercial-safe, 0% AI Hub / 0% CC-BY-NC) |
| Cohere Transcribe 2.0 · 2B | [FluidInference · Core ML f16 @ 3e9a4f2e](https://huggingface.co/FluidInference/cohere-transcribe-2.0-coreml/tree/3e9a4f2e3a86282173b26554533434beae79d29e), converted from [Cohere Labs 2B](https://huggingface.co/CohereLabs/cohere-transcribe-2.0) | Apache-2.0 |
| EmbeddingGemma 2 Transcribe · English files | [mlboydaisuke (john-rocky) · Core AI @ 76865ae4](https://huggingface.co/mlboydaisuke/EmbeddingGemma-2-Transcribe-CoreAI/tree/76865ae46793e05617c2a7420454b0c7eb8541a4) | [Apache-2.0](https://huggingface.co/mlboydaisuke/EmbeddingGemma-2-Transcribe-CoreAI/blob/76865ae46793e05617c2a7420454b0c7eb8541a4/LICENSE) and the [Gemma Prohibited Use Policy](https://ai.google.dev/gemma/prohibited_use_policy) |

**EmbeddingGemma 2** uses [Google DeepMind’s audio encoder](https://huggingface.co/google/embeddinggemma-2/tree/914f7f89142e33e77833254d9c9b90c3cef7303b) and [mlboydaisuke’s independently trained reader v2](https://huggingface.co/mlboydaisuke/EmbeddingGemma-2-Transcribe-Reader). Its [original NOTICE](https://huggingface.co/mlboydaisuke/EmbeddingGemma-2-Transcribe-CoreAI/blob/76865ae46793e05617c2a7420454b0c7eb8541a4/NOTICE) credits the conversion, [LibriSpeech corpus](https://www.openslr.org/12) (CC BY 4.0) and [lexicon](https://www.openslr.org/11). The installer retains both `LICENSE` and `NOTICE`. 이 모델을 배포할 때는 두 파일을 함께 보존하고 Gemma 사용 제한 정책을 따라야 합니다.

The manifests for [Hy-MT](Sources/AirTranslate/Models/HyMTTranslationOptions.swift), [Cohere and KoASR](Sources/AirTranslate/Models/CohereTranscribeOptions.swift) and [EmbeddingGemma](Sources/AirTranslate/Services/EmbeddingGemmaModelStore.swift) specify the download paths, sizes and SHA-256 digests.

## Apple frameworks and external services · 시스템 기능과 외부 서비스

macOS supplies Speech, Translation, Natural Language, Foundation Models, system speech synthesis, Core ML, Core AI and SF Symbols. Apple manages its own models and language packs. [Apple’s macOS license agreement](https://www.apple.com/legal/sla/) applies.

**BYOK (Bring Your Own Key) architectural boundary · 개인 키 기반 클라우드 분리 원칙:** AirTranslate (Apache-2.0) does **not** bundle, redistribute, or host any cloud provider’s model weights or shared API keys. Users configure their own accounts and API keys directly in macOS Keychain, and each provider’s own terms, billing, privacy policy, and preview conditions apply.

AirTranslate(Apache-2.0)는 어떤 클라우드 제공자의 모델 가중치나 공용 API 키도 포함·재배포하지 않습니다. 모든 선택형 클라우드 엔진은 사용자 개인 키(BYOK)로 직접 호출하며 각 제공자의 약관·과금·Preview 조건이 적용됩니다.

### Microsoft AI (MAI) licensing clarification · Microsoft MAI 라이선스 명확화

- **Proprietary closed-weight models:** `MAI-Transcribe-2`, `MAI-Transcribe-2.5`, `MAI-Transcribe-2-Streaming`, `MAI-Voice-2.1`, and `MAI-Voice-2.1-Flash` are proprietary Microsoft AI models. They are **not** open-source or open-weight models, and no MAI model weights are distributed with AirTranslate.
- **Commercial APIs vs. MAI Labs web playground:** Microsoft’s consumer web playground (`microsoft.ai` / MAI Labs) is restricted to personal, non-commercial use only. **AirTranslate does NOT use MAI Labs.** AirTranslate calls commercial cloud APIs using the user’s own credentials: **Azure Speech / Microsoft Foundry** for transcription, and **OpenRouter** for MAI-Voice synthesis.
- **Public Preview status:** `MAI-Transcribe-2.5` and `MAI-Transcribe-2-Streaming` are Public Preview services provided without a service-level agreement (SLA) under the [Supplemental Terms of Use for Microsoft Azure Previews](https://azure.microsoft.com/support/legal/preview-supplemental-terms/).
- **Speaker consent:** Users must obtain any legally required consent before recording or transcribing third-party voices.

### Responsibility & liability boundary · 책임 소재 및 면책 고지

- **Scope of Apache-2.0:** AirTranslate's [Apache-2.0](LICENSE) license (including Section 7 *Disclaimer of Warranty* and Section 8 *Limitation of Liability*) applies **solely to AirTranslate's open-source client code**. It does not bundle, redistribute, relicense, or grant any commercial or non-commercial usage rights for proprietary cloud models (including Microsoft MAI) or third-party downloadable weights.
- **User and deployer responsibility:** Responsibility rests with the user or deploying organization that enables an optional cloud API (BYOK) or downloads an optional on-device model. This includes verifying commercial vs. non-commercial eligibility, complying with each provider's current terms and prohibited-use policies (such as Microsoft Product Terms, Azure Preview no-SLA terms, and the Google Gemma Prohibited Use Policy), obtaining speaker consent, covering API billing, and meeting applicable legal obligations.
- **Disclaimer:** Under Apache-2.0 ("AS IS"), AirTranslate authors and contributors assume no liability for third-party term changes, service outages, billing charges, or non-compliant use of external models or APIs. This notice is informational and does not constitute legal advice.

AirTranslate의 [Apache-2.0](LICENSE) 라이선스(제7조 보증 부인·제8조 책임 제한 포함)는 **AirTranslate 오픈소스 클라이언트 코드에만 적용**됩니다. 비공개 클라우드 모델(Microsoft MAI 포함)이나 선택형 다운로드 모델의 가중치를 포함·재배포·재라이선스하거나 사용 권한을 부여하지 않습니다. 선택형 클라우드 API(BYOK)를 연결하거나 온디바이스 모델을 내려받아 사용하는 경우 상업·비상업 이용 적격성 확인, 제공자 최신 약관·금지 사용 정책 준수(Microsoft Product Terms, Azure Preview 무 SLA 조건, Google Gemma 금지 사용 정책 등), 화자 동의 확보, API 과금 부담 및 관련 법령 준수 **책임은 해당 사용자 또는 도입 조직에 있습니다.** Apache-2.0("AS IS")에 따라 제작자와 기여자는 제3자 약관 변경, 서비스 장애, 과금, 외부 모델·API의 약관 위반 사용에 대해 책임을 지지 않습니다. 본 안내는 정보 제공 목적이며 법률 자문이 아닙니다.

### Complete cloud provider license & terms matrix · 전체 클라우드 모델 라이선스 및 약관

| Provider · 제공자 | Models used in AirTranslate · 사용 모델 | License / access · 라이선스 | Governing terms · 적용 약관 |
| --- | --- | --- | --- |
| **Apple** | Speech, Translation, Core ML, Core AI, ScreenCaptureKit | Proprietary OS frameworks (on-device) | [Apple macOS SLA](https://www.apple.com/legal/sla/) |
| **Microsoft AI (MAI)** | `MAI-Transcribe-2`, `MAI-Transcribe-2.5` (Preview), `MAI-Transcribe-2-Streaming` (Preview), `MAI-Voice-2.1`, `MAI-Voice-2.1-Flash` | Proprietary · BYOK commercial API (Azure Speech / Foundry / OpenRouter; **not** MAI Labs playground) | [Microsoft Product Terms](https://www.microsoft.com/licensing/terms), [Azure Preview Terms](https://azure.microsoft.com/support/legal/preview-supplemental-terms/), [OpenRouter Terms](https://openrouter.ai/terms) |
| **OpenAI** | `gpt-realtime-translate`, `gpt-live-transcribe`, `gpt-transcribe`, `gpt-6-luna` | Proprietary · BYOK | [OpenAI Terms of Use](https://openai.com/policies/terms-of-use/) |
| **Google Gemini** | `gemini-4-live-translate`, `gemini-transcribe-live-1`, `gemini-3.8-flash-tts`, `gemini-3.8-flash-lite-tts` | Proprietary · BYOK | [Gemini API Additional Terms](https://ai.google.dev/gemini-api/terms) |
| **Meta** | `muse-voice-transcribe-1.0` | Proprietary · BYOK | [Meta Developer Documentation](https://dev.meta.ai/docs/overview) |
| **Nari Labs** | `qwen3-asr-fast`, `qwen3-asr` (free beta retired) | Proprietary API · BYOK | [Nari Labs Pricing & Terms](https://narilabs.com/pricing/) |
| **SpaceXAI (xAI)** | `grok-voice-transcribe-2.0` | Proprietary · BYOK | [xAI Terms of Service](https://x.ai/legal/terms-of-service) |
| **Alibaba Cloud · QwenCloud** | `qwen3.8-livetranslate-flash-realtime`, `qwen-audio-4-live`, `qwen-audio-4-asr-streaming`, `qwen-audio-4-asr`, `qwen-audio-4-tts`, `qwen-audio-3.1-realtime-plus`, `qwen-audio-3.1-realtime-flash`, `qwen-audio-3.1-asr-flash-filetrans` | Proprietary · BYOK (Singapore region) | [QwenCloud Documentation](https://docs.qwencloud.com/developer-guides/getting-started/introduction) |
| **Soniox** | `stt-rt-v6` | Proprietary · BYOK | [Soniox Pricing & Terms](https://soniox.com/pricing) |
| **Mistral AI** | `voxtral-mini-transcribe-realtime-3-1` (Public Preview) | Proprietary · BYOK (Preview) | [Mistral AI Terms of Service](https://mistral.ai/terms/) |
| **TypeSafe (Jev)** | `/v1/systemone` (experimental, off by default) | Proprietary · BYOK | Provider account terms |

See [engine selection](README.md#engines), [model IDs](Sources/AirTranslate/Models/ProcessingModeInfo.swift), [Microsoft MAI guide](docs/microsoft-mai-audio.md), [Qwen guide](docs/qwen-livetranslate.md), and the [privacy notice](Release/PRIVACY-NOTICE.md) for setup and data flow.

## Documentation and verification · 문서와 검증 도구

The [website](docs/index.html) requests [Inter](https://github.com/google/fonts/blob/main/ofl/inter/OFL.txt) and [Plus Jakarta Sans](https://github.com/google/fonts/blob/main/ofl/plusjakartasans/OFL.txt) from Google Fonts. Both use the SIL Open Font License 1.1.

The [December 2026 accessibility](https://github.com/himomohi/AirTranslate/pull/35) and [audio checks](https://github.com/himomohi/AirTranslate/pull/36) used the following tools outside the app. **Whisper base.en was used only to compare the English transcript before and after packet assembly.** No test weights, keynote media or recordings are shipped with AirTranslate.

**Whisper base.en은 이번 음성 처리 전후의 영어 전사를 비교하는 데만 사용했습니다.** 검증에 사용한 모델, 영상과 도구는 앱에 포함되지 않습니다. 한국어 자막은 검증에 쓴 영상에 들어 있던 자막입니다.

| Use | Source and terms |
| --- | --- |
| Verification model | [OpenAI Whisper](https://github.com/openai/whisper/blob/main/LICENSE) and the [Systran/faster-whisper-base.en conversion @ 3d3d5dee](https://huggingface.co/Systran/faster-whisper-base.en/tree/3d3d5dee26484f91867d81cb899cfcf72b96be6c) (MIT). The conversion’s model card identifies [openai/whisper-base.en](https://huggingface.co/openai/whisper-base.en) as its source. |
| Local speech recognition | [faster-whisper 1.2.1](https://github.com/SYSTRAN/faster-whisper) and [CTranslate2 4.9.5](https://github.com/OpenNMT/CTranslate2) (MIT), CPU int8. [NumPy](https://numpy.org/doc/stable/license.html) handled PCM input. |
| Audio and allocation checks | [FFmpeg 7.1.5](https://ffmpeg.org/legal.html) (GPL-2.0-or-later build), [Swift 6.2.4](https://www.swift.org/about/), [AddressSanitizer](https://clang.llvm.org/docs/AddressSanitizer.html) and [jemalloc 5.3.0](https://github.com/jemalloc/jemalloc/blob/5.3.0/COPYING) (BSD-2-Clause). The Linux checks covered portable Swift logic. |
| Accessibility checks | [Playwright 1.62.1](https://github.com/microsoft/playwright) (Apache-2.0), [Chromium 156](https://chromium.googlesource.com/chromium/src/+/main/LICENSE) (BSD-style and component licenses), [axe-core 4.11.1](https://github.com/dequelabs/axe-core) (MPL-2.0) and [Python](https://docs.python.org/3/license.html) unit tests. |
| Review, test source and recording | Google Stitch Loop supplied the findings. OpenAI Codex assisted development. The speech sample came from the [OpenAI DevDay 2026 keynote](https://www.youtube.com/watch?v=Fls_onRviPM) at 00:22.04–01:02.04. The private demonstration used OpenAI Capture and Cirro 0.4.0. |
| Release tools | The [local release harness](script/release_harness.sh) uses [Bash](https://www.gnu.org/software/bash/), [CMake](https://cmake.org/licensing/), Python and Apple's Xcode and macOS utilities. [ShellCheck 0.11.0](https://github.com/koalaman/shellcheck/tree/v0.11.0) (GPL-3.0) checked the scripts. [GitHub CLI](https://github.com/cli/cli/blob/trunk/LICENSE) (MIT) manages the release metadata. These tools run outside the app. |
