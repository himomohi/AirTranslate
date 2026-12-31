# Qwen Audio options

AirTranslate supports Qwen-Audio-4 (`qwen-audio-4-live`, `qwen-audio-4-asr-streaming`, `qwen-audio-4-asr`, `qwen-audio-4-tts`), Qwen Audio 3.1 (`qwen-audio-3.1-realtime-plus`, `qwen-audio-3.1-realtime-flash`, `qwen-audio-3.1-asr-flash-filetrans`), and Qwen3.8 LiveTranslate (`qwen3.8-livetranslate-flash-realtime`). All use the user's Alibaba Cloud Singapore API key.

## Shared setup

1. Prepare an Alibaba Cloud Model Studio API key for the Singapore region (`ap-southeast-1`). **Only** Qwen3.8 LiveTranslate requires a workspace ID. All Qwen-Audio-4 models and Qwen Audio 3.1 models authenticate with the Singapore API key without a workspace ID.
2. In AirTranslate, open **Settings → API Keys → Alibaba Cloud · Qwen** and enter the key. Enter the workspace ID itself, not a URL, only if you use Qwen3.8 LiveTranslate.
3. The API key is stored in the dedicated macOS Keychain item `AirTranslate.Qwen`. The workspace ID and selected model preferences are local app preferences. A saved key only means local configuration is present; it does not confirm account authorization, quota, or paid access.

## Realtime translation & streaming recognition

Choose **Qwen LiveTranslate** in the main mode picker. Select one of these models:

| Model | Endpoint | Behavior |
| --- | --- | --- |
| `qwen3.8-livetranslate-flash-realtime` | `wss://{workspace}.ap-southeast-1.maas.aliyuncs.com/api-ws/v1/realtime` | Dedicated realtime translation model with `session.finish`/`finished` lifecycle. |
| `qwen-audio-4-live` | `wss://ap-southeast-1.maas.qwencloudapi.com/api-ws/v1/live?model=qwen-audio-4-live` | Native full-duplex voice interaction model (`session.model = "beta"`, `delegation.type = "none"`, `voice = "zhixia"`). Uses translation instructions and optional spoken output. Active $0.00065/s (≈ US$0.039/min), standby $0.000325/s (checked 2026-12-31). |
| `qwen-audio-3.1-realtime-plus` | `wss://maas.qwencloudapi.com/api-ws/v1/realtime` | Qwen Audio Realtime WebSocket protocol with `server_vad` and translation instructions. |
| `qwen-audio-3.1-realtime-flash` | `wss://maas.qwencloudapi.com/api-ws/v1/realtime` | Lower-cost variant using the same Qwen Audio Realtime WebSocket protocol. |
| `qwen-audio-4-asr-streaming` | `wss://ap-southeast-1.maas.qwencloudapi.com/api-ws/v1/inference` | 153-language streaming ASR (`run-task` / binary PCM16 / `finish-task`, `intermediate_result_enabled: true`). Feeds finalized source captions into Apple Translation or source-only mode. $0.00005/s (US$0.003/min · US$0.18/hr, checked 2026-12-31). |

## File transcription

Open **Settings → General → Qwen Audio File Transcription**. Choose a model and enter a public HTTPS audio URL that QwenCloud can fetch (AirTranslate never uploads local files in this workflow):

- **`qwen-audio-4-asr`** (default): Synchronous HTTP transcription via `/api/v1/services/aigc/multimodal-generation/generation` for audio up to 5 minutes across 153 languages ($0.00003/s, checked 2026-12-31).
- **`qwen-audio-3.1-asr-flash-filetrans`**: Asynchronous task transcription for recordings up to 12 hours / 2 GB.

## Translated speech output (TTS)

Select **Qwen Audio 4 TTS** (`qwen-audio-4-tts`) in **Settings → Output → Translated speech model** or the main speech picker. It synthesizes translated text across 138 languages via SSE streaming (`POST /api/v1/services/audio/tts/SpeechSynthesizer`, 24 kHz mono PCM16, $0.20 / 10,000 characters, checked 2026-12-31) with selectable preset v4 voices (`longanlingxin_v4`, `longanhuan_v4`, `longanlingxi_v4`, `longanfengyue_v4`, `xunanchuan_v4`, `tangxiaoning_v4`).

## Data, storage, and licensing

- All Qwen models are proprietary cloud APIs accessed with your own Singapore API key (BYOK). No Qwen model weights are bundled in AirTranslate.
- Realtime audio is sent to Alibaba Cloud Singapore only after capture starts. Qwen TTS sends only translated text. File transcription sends only the entered public HTTPS URL.
- The API key stays in macOS Keychain (`AirTranslate.Qwen`) and is never sent to redirected hosts or transcript result hosts.
- Saving live transcript files remains opt-in.

## Official model documentation

- [Qwen-Audio-4-Live](https://www.qwencloud.com/models/qwen-audio-4-live?region=ap-southeast-1&service-site=international)
- [Qwen-Audio-4-ASR](https://www.qwencloud.com/models/qwen-audio-4-asr?region=ap-southeast-1&service-site=international)
- [Qwen-Audio-4-TTS](https://www.qwencloud.com/models/qwen-audio-4-tts?region=ap-southeast-1&service-site=international)
- [Qwen-Audio-Live WebSocket access](https://docs.qwencloud.com/api-reference/qwen-audio-live/websocket-access)
- [Qwen-Audio-ASR-Streaming WebSocket guide](https://docs.qwencloud.com/api-reference/speech-recognition/qwen-audio-asr-streaming/websocket-api)
- [Qwen-Audio-ASR HTTP API](https://docs.qwencloud.com/api-reference/speech-recognition/qwen-audio-asr/http-api)
- [Qwen-Audio-TTS HTTP API](https://docs.qwencloud.com/api-reference/speech-synthesis/qwen-audio-tts/http-api)
- [QwenCloud Model Pricing](https://docs.qwencloud.com/developer-guides/getting-started/model-prices)
- [Qwen Audio 3.1 Realtime Plus](https://www.qwencloud.com/models/qwen-audio-3.1-realtime-plus)
- [Qwen Audio 3.1 ASR Flash Filetrans](https://www.qwencloud.com/models/qwen-audio-3.1-asr-flash-filetrans)
