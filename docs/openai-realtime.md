# OpenAI Realtime & Responses Protocol Notes

AirTranslate connects directly to OpenAI using the user's API key stored in macOS Keychain (`AirTranslate.OpenAI`). Protocol behavior below reflects OpenAI's published API reference as of **2026-12-24**.

## 1. Realtime Translation (`gpt-realtime-translate`)

- **Endpoint**: `wss://api.openai.com/v1/realtime/translations?model=gpt-realtime-translate` (built with `URLComponents`).
- **Audio format**: 24 kHz PCM16 mono little-endian (`session.input_audio_buffer.append`, encoded with `JSONEncoder`).
- **Supported `session.update` fields only**:
  - `session.audio.output.language` (normalized ISO language code, e.g. `ko`, `en`, `zh`, `fil`).
  - `session.audio.input.transcription`: `{ "model": "gpt-realtime-whisper" }` when `includeTranslationInputTranscript` is enabled, or explicit JSON `null` when disabled.
  - `session.audio.input.noise_reduction`: `{ "type": "near_field" | "far_field", "strength": 0.0...1.0 }`, or explicit JSON `null` when disabled.
- **Fields never sent**: `output.modalities`, `output.voice`, `turn_detection`, `prompt`, `keywords`, `source_language`, `format`.
- **Graceful stop (`finishAndDrain`)**: sends `{ "type": "session.close" }`, waits bounded time (default `2s`) for `session.closed`, and flushes pending throttled source/target translation deltas before resetting buffers.
- **Pricing & billing**: flat **$0.034/min** of audio duration. Muting local speaker playback does **not** disable server-side audio synthesis or billing. Optional `gpt-realtime-whisper` source transcription may be billed separately by OpenAI.

## 2. Realtime Transcription (`?intent=transcription`)

- **Endpoint**: `wss://api.openai.com/v1/realtime?intent=transcription` (`model` query parameter is omitted from the WebSocket URL).
- **Audio format**: `audio/pcm` at 24 kHz (`input_audio_buffer.append`, encoded with `JSONEncoder`).
- **Model-specific configuration**:

| Field | `gpt-live-transcribe` ($0.017/min) | `gpt-transcribe` ($0.0045/min) | `gpt-realtime-whisper` (legacy, $0.017/min) |
| --- | --- | --- | --- |
| `delay` | `minimal` / `low` (default) / `medium` / `high` / `xhigh` | **Omitted** | Sent |
| Language hints | `languages: [...]` (omitted when `autoDetectLanguages` is true) | `languages: [...]` (omitted when `autoDetectLanguages` is true) | Single `language` hint (omitted when auto-detect) |
| `prompt` / `keywords` | Supported (`prompt` trimmed ≤500 chars; `keywords` ≤50 items, ≤64 chars, rejects `<`, `>`, `\r`, `\n`) | Supported | **Omitted** |
| `turn_detection` | Explicit JSON `null` (no server/semantic VAD) | `semantic_vad` (default, with `eagerness`) or `server_vad` (`threshold: 0.42`, `prefix_padding_ms: 120`, `silence_duration_ms: 300`) | Explicit JSON `null` |
| `noise_reduction` | Resolved `{ type, strength }` or explicit JSON `null` | Resolved `{ type, strength }` or explicit JSON `null` | Resolved `{ type, strength }` or explicit JSON `null` |

- **Noise reduction `auto` mode**: resolves to `near_field` for `.microphone` input and `null` (off) for macOS `.systemAudio` captures.
- **Graceful stop (`finishAndDrain`)**: sends `{ "type": "input_audio_buffer.commit" }` and waits briefly (bounded) before closing.
- **Diagnostics**: both translation and transcription modes surface only allowlisted error codes (`invalid_event`, `unknown_parameter`, `invalid_value`, `invalid_api_key`, `insufficient_quota`, `rate_limit_exceeded`, `model_not_found`) and safe parameter names. Raw `error.message` is never exposed.
- **Backpressure**: `onAudioBackpressureDrop` reports cumulative dropped chunk counts without forcing callers to terminate on a single drop.

## 3. Text Translation (`POST /v1/responses`)

- **Default model**: `gpt-6-luna` ($0.10 input / $0.50 output / $0.01 cached per 1M tokens) with `reasoning: { "effort": "none" }`.
- **Blocked/redirected IDs**: realtime audio models (`gpt-realtime*`) and deprecated models (`gpt-4o*`, `gpt-4.1*`, `gpt-5`, `gpt-5-mini`, `gpt-5-nano`, `gpt-5-pro`) resolve to `gpt-6-luna`.
- **Error & retry handling**:
  - Non-retryable `4xx` responses from streaming fail immediately without sending a second non-streaming request.
  - Retryable `429` and `5xx` responses honor numeric and HTTP-date `Retry-After` headers (capped at 10 s).
  - Multi-part `output[].content[].text` items are joined with `\n` instead of taking only the first item.
  - Raw `error.message` is redacted; only allowlisted `error.code` values are included in localized errors.

## 4. Shared Audio Output (`OpenAIRealtimeAudioOutput`)

- Uses C1-smooth `tanhf` soft limiting above threshold `0.85` instead of hard clipping at `1.6×` gain.
- Exposes an optional `onFailure: (@Sendable () -> Void)?` callback invoked on audio route start failures while remaining backward-compatible with Gemini and Qwen callers.
