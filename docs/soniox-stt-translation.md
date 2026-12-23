# Soniox STT RT v6 (Realtime STT & One-Way Translation)

Optional Soniox provider slice using `stt-rt-v6` over a single WebSocket for
16 kHz mono PCM streaming transcription and optional direct mid-sentence
one-way translation.

> This slice adds standalone model, Keychain store, service, copy, docs, and
> unit test files without modifying existing AirTranslate wiring yet.

## Protocol Contract

- **Endpoint:** `wss://stt-rt.soniox.com/transcribe-websocket`
- **Authentication:** HTTP upgrade header `Authorization: Bearer <SONIOX_API_KEY>`.
  The legacy JSON `api_key` field in the initial config message is deprecated
  (scheduled to stop working January 15, 2027) and is intentionally omitted
  from `SonioxSessionConfig`.
- **Initial Config JSON (text frame):**
  - `model`: `"stt-rt-v6"`
  - `audio_format`: `"pcm_s16le"`
  - `sample_rate`: `16000`
  - `num_channels`: `1`
  - `enable_endpoint_detection`: `true`
  - `language_hints` (optional): ISO 639-1 array (biases recognition without
    restricting it)
  - `translation` (optional): `{ "type": "one_way", "target_language": "<code>" }`
    when translating to a target language different from the source language;
    omitted in transcribe-only mode
- **Audio Frames:** Raw binary `pcm_s16le` mono 16 kHz frames (3,200 bytes =
  100 ms per chunk, no WAV header).
- **Manual Finalization (optional):** Text frame `{"type":"finalize"}`; the
  server confirms with a final `<fin>` control token.
- **End-of-Audio Signal:** Empty **text** frame (`""`). Sending an empty binary
  frame is treated as an empty audio chunk and does **not** end the stream. Keep
  reading until the server responds with `finished: true`.
- **Server Responses:**
  - `tokens[]`: `text`, `is_final`, `translation_status`
    (`"original"` | `"translation"` | `"none"`), optional `language`.
  - Control tokens: `<end>` (semantic endpoint detection boundary) and `<fin>`
    (manual finalization boundary). Both are stripped from caption text and used
    to finalize utterances cleanly without duplication.
  - `finished: true`: marks end of stream; any remaining buffered text is
    finalized and emitted before closing.
  - Errors: `error_code` / `error_type` / `error_message` mapped to redacted,
    localized `SonioxTranslationError` cases. Raw `error_message` values are
    never logged or surfaced.

## Security & Reliability

- **Keychain Storage:** `SonioxAPIKeyStore` uses `APIKeyStoreCache` with service
  `"AirTranslate.Soniox"` and account `"SONIOX_API_KEY"`, non-interactive
  `LAContext` reads, `kSecUseAuthenticationUISkip` presence checks, and atomic
  update/add mutations. Keys are trimmed and constrained to printable non-space
  ASCII (`0x21...0x7E`) to block header injection.
- **Transport Hardening:** Uses `URLSessionConfiguration.ephemeral` (no cache,
  cookies, or credential storage) and rejects all HTTP redirects via
  `SonioxRejectRedirects` so the `Authorization` header never leaks to another
  host.
- **Concurrency & Bounds:** Session generation UUID rejects stale events after
  stop/restart and namespaces utterance IDs. Outbound queue is bounded to 48
  pending 100 ms audio chunks. `finish()` drains queued audio, sends `""`, and
  waits via `LockConditionWaiters` with a configurable timeout for
  `finished: true` and in-flight handler delivery.
- **Privacy:** Zero raw transcripts, error bodies, or API keys are written to
  logs or surfaced in error strings.

## Languages & Pricing

- Supports 60+ languages (`SonioxTranslationModel.supportedLanguageCodes`),
  including `en`, `ko`, `ja`, `zh`, `es`, `fr`, `de`, and `vi`. Tagalog is sent
  as `tl` (`fil` is normalized to `tl`).
- Soniox bills by tokens (`stt-rt-v6` real-time transcription is listed at
  approximately `$0.12/hr`, and real-time translation adds output tokens).
  Always verify current rates at [Soniox Pricing](https://soniox.com/pricing).

## References

- [Soniox WebSocket API Reference](https://docs.soniox.com/api-reference/stt/websocket-api)
- [Soniox Real-Time Translation](https://docs.soniox.com/translation/stt-translation/rt-translation)
- [Soniox Supported Languages](https://docs.soniox.com/stt/concepts/supported-languages)
- [Soniox Endpoint Detection](https://docs.soniox.com/stt/rt/endpoint-detection)
- [Soniox Manual Finalization](https://docs.soniox.com/stt/rt/manual-finalization)
- [Soniox Pricing](https://soniox.com/pricing)
