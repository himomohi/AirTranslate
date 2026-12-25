# 번역 음성의 장치 조회와 Mistral 부분 자막 처리

2026년 12월 25일 Stitch Loop에서 지적한 두 경로를 [GitHub 기준 코드 599fb1a](https://github.com/himomohi/AirTranslate/tree/599fb1a4d6eb2fc63e5c40511640ee7f32451f6c)와 비교했다. 보고서의 UI 멈춤과 처리량 저하는 검증할 가설이다. 아래 시간은 이 비교를 위해 Mac에서 직접 측정했다.

## 이미 해결된 동작과 남은 비용

| 경로 | 기준 코드에서 확인한 동작 | 이번 예제의 범위 |
| --- | --- | --- |
| [Apple 번역 음성](https://github.com/himomohi/AirTranslate/blob/599fb1a4d6eb2fc63e5c40511640ee7f32451f6c/Sources/AirTranslate/Services/TranslatedSpeechOutput.swift#L82-L112) | 메인 큐에 도착한 [유효 PCM 버퍼마다](https://github.com/himomohi/AirTranslate/blob/599fb1a4d6eb2fc63e5c40511640ee7f32451f6c/Sources/AirTranslate/Services/TranslatedSpeechOutput.swift#L274-L298) `setDevice`를 호출한다. UID가 있으면 [전체 장치 목록](https://github.com/himomohi/AirTranslate/blob/599fb1a4d6eb2fc63e5c40511640ee7f32451f6c/Sources/AirTranslate/Services/SpeechOutputDeviceCatalog.swift#L19-L70)을 조회한다. 기본 출력은 UID가 없어 이 열거가 없다. | 재생 중 같은 UID의 조회를 건너뛰고 명시적 조회는 UID로 직접 수행한다. |
| [Mistral 누적](https://github.com/himomohi/AirTranslate/blob/599fb1a4d6eb2fc63e5c40511640ee7f32451f6c/Sources/AirTranslate/Services/MistralRealtimeTranscriber.swift#L495-L553) | `done`까지 한 항목을 유지한다. 조각마다 누적 문자열의 공백을 제거하고 [수신 루프](https://github.com/himomohi/AirTranslate/blob/599fb1a4d6eb2fc63e5c40511640ee7f32451f6c/Sources/AirTranslate/Services/MistralRealtimeTranscriber.swift#L341-L399)에서 화면 콜백을 기다린다. [세션 저장소](https://github.com/himomohi/AirTranslate/blob/599fb1a4d6eb2fc63e5c40511640ee7f32451f6c/Sources/AirTranslate/Services/TranslationSessionStore.swift#L9413-L9466)도 다시 공백을 제거한다. | 새 조각의 공백 경계만 처리하고 부분 자막 전달을 수신 루프에서 분리한다. 같은 원문과 언어가 반복되면 화면을 다시 쓰지 않는다. |

[기존 장치 복구 패치](https://github.com/himomohi/AirTranslate/commit/96cd575b77f85070e35e44a0e0ea013774be6129)의 UID 유지·재연결 처리와 [Mistral 도입 코드](https://github.com/himomohi/AirTranslate/commit/7029111c6c99c110b2b1496145d122b480da23a8)의 최종문 교체·세대 격리·종료 대기는 보존 조건이다. 다른 엔진의 자막 분할, OpenAI 세션 설정, 업데이트와 배포는 수정 범위에서 제외했다.

## Swift 적용 예시

[SpeechDevicePlayer](../Sources/AirTranslate/Services/TranslatedSpeechOutput.swift)는 PCM 준비 단계에서만 재사용 여부를 판단한다. 명시적인 `setDevice` 자체에 같은 UID를 무시하는 조건을 넣으면 USB 재연결 후 새 장치 ID를 놓칠 수 있다.

```swift
func preparePlaybackRoute(uid: String?) {
    guard needsRouteRefresh || uid != outputDeviceUID else { return }
    setDevice(uid: uid)
}
```

- [장치 목록 변경](../Sources/AirTranslate/Services/TranslationSessionStore.swift)과 엔진 구성 변경은 선택 UID를 다시 해석한다. 분리되면 UID를 남기고 ID만 `nil`로 바꿔 기본 출력을 따른다. 정지나 재생 실패 후 첫 버퍼도 다시 확인한다.
- [장치 카탈로그](../Sources/AirTranslate/Services/SpeechOutputDeviceCatalog.swift)는 `kAudioHardwarePropertyTranslateUIDToDevice`로 UID를 해석하고 출력 채널을 검사한다. 알 수 없는 ID와 입력 전용 장치는 거절한다. 속성 조회 실패 시 기존 목록 조회를 사용한다. 설정 화면의 전체 목록 표시와 실제 출력 장치 일치 검사는 유지한다.
- 이미 연결된 장치의 지정에 실패하면 다른 스피커로 임의 재시도하지 않는다. 기존 큐의 재배치·완료·실패 처리는 그대로 둔다.

[MistralRealtimeTranscriber](../Sources/AirTranslate/Services/MistralRealtimeTranscriber.swift)의 수신 잠금 안에서 부분 자막을 처리하는 핵심 분기다.

```swift
if case .delta(let text) = event, publishInterval > .zero {
    try ledger.appendDelta(text)
    schedulePartialLocked(generation: token)
    return []
}
if case .done = event {
    trailingFlush?.cancel()
    trailingFlush = nil
    precedingPartial = partialDelivery
}
return try ledger.apply(event)
```

- 첫 유효 부분 자막을 즉시 예약한다. 이후에는 직전 예약 시점부터 50ms를 기준으로 최신 가설 한 개만 남긴다. 발화가 잠시 끊겨도 마지막 가설을 보낸다. 콜백이 길어질 때도 수신은 계속하고 콜백은 겹치지 않는다.
- 끝 공백은 별도 보관했다가 다음 글자 앞에 복원한다. 1MiB 상한에는 화면에서 생략한 공백도 포함한다. 상한을 넘으면 기존 `backlog` 오류를 반환한다.
- 최종문은 50ms를 기다리지 않는다. 잠금 밖에서 진행 중인 부분 콜백만 기다린 뒤 같은 `itemID`를 교체한다. 서버가 앞부분을 고쳐도 원문 전체를 반영한다. 빈 최종문은 가설을 지우고 최종 언어 변경은 번역 방향에 반영한다. `finish()`는 최종 콜백까지 기다린다. 중지·실패·재시작 시 이전 세대의 작업을 취소한다.
- `flush_done`이나 임의의 바이트 경계에서 가설을 확정하지 않는다. 부분 자막과 동일한 최종문도 저장·번역 단계를 거친다.

## 로컬 실측

Apple M1 Pro, 메모리 16GB, macOS 27.4, Swift 6.4.4, arm64 Debug에서 동일한 [벤치마크](../Tests/AirTranslateCoreTests/SpeechStreamingBenchmarks.swift)를 변경 전후에 실행했다. 100개 입력으로 누적과 콜백을 예열한 뒤 각각 3개 표본의 중앙값을 사용했다. 기준 코드에서도 `play`의 무조건적인 `setDevice` 호출을 `preparePlaybackRoute`로 분리해 측정 경계를 맞췄다.

| 측정 대상 | 기존 | 개선 | 시간 감소 |
| --- | ---: | ---: | ---: |
| 실제 연결 스피커의 동일 경로 준비 1,000회 | 163.391ms | 0.256ms | 99.84% |
| 누적기 4,500개 | 3.858ms | 2.810ms | 27.2% |
| 누적기 9,000개 | 9.792ms | 5.567ms | 43.1% |
| 누적기 18,000개 | 26.616ms | 11.120ms | 58.2% |
| 18,000개 중 100개 단위 처리 시간 p95 | 0.214ms | 0.063ms | 70.7% |
| 모의 소켓에 4,500개 일괄 입력부터 최종 콜백·종료까지 | 112.933ms | 18.705ms | 83.4% |

- 스피커 측정은 최초 선택 뒤의 경로 준비만 포함한다. 별도 주입형 조회기의 호출은 최초 선택을 포함해 1,001회에서 1회로 줄었다. 실제 HAL IPC 횟수, 음성 합성·재생, 사용자 체감 지연은 이 수치로 알 수 없다.
- 누적기 측정은 매 조각에서 표시 문자열을 꺼낸다. 4배 입력에서 처리 시간은 6.90배에서 3.96배가 됐다. p95는 각 표본의 연속 100개 단위 180구간에서 구하고 세 값의 중앙값을 썼다. 표시 문자열의 바이트 수 합계가 세 길이 모두 일치했다. 별도 회귀 검사에서는 원문 바이트와 최종 정정도 대조했다.
- 모의 소켓에서는 실제 수신 루프를 사용하고 `@MainActor`에서 콜백을 세었다. 개선 후에는 4,500개가 모두 50ms 안에 처리되어 부분 콜백은 4,500회에서 1회로 줄었고 최종 콜백은 양쪽 모두 1회였다. 이 시험은 화면 그리기, 실제 네트워크, 음성 인식과 번역 모델을 포함하지 않는다.
- 전후 각 3회라 표본이 작다. 실제 속도로 들어오는 입력은 병합 횟수가 달라진다. 이전 가설을 화면이 보유하면 Swift의 문자열 복사가 발생할 수 있고 플로팅 자막의 비교와 렌더링 비용도 남는다.

## 장시간 검증 설계와 중단 기준

다음은 추가 검증 계획이다. 안정적인 경로에서는 장치 조회로 인한 메인 스레드 대기가 줄고, 짧은 시간에 조각이 몰릴 때는 화면 갱신 부담이 줄 것으로 예상한다. 간격이 50ms보다 긴 조각은 대개 각각 전달된다. 이 단계의 품질과 CPU·메모리 개선은 아직 측정하지 않았다.

| 항목 | 입력과 지표 | 통과 기준 제안 |
| --- | --- | --- |
| 실시간 60분 | 같은 Mac, Release 설정, 표시 창과 언어 조합을 고정한다. 같은 시각표에 따라 합성 프레임을 초당 평균 5개, 총 18,000개 재생한다. 짧은 폭주와 침묵, 문두 교정, 언어 전환, 정지·재개를 넣는다. | 첫 가설과 최종문에 병합 대기를 추가하지 않는다. 첫 표시와 최종 반영 p95가 기준보다 10ms 넘게 증가하지 않아야 한다. 후속 부분 자막은 메인 큐가 한산할 때 p95 추가 지연 60ms 이내를 목표로 한다. |
| 자막 보존 | 한국어·영어·일본어, 결합 문자, 내부 공백, 반복 단어, 빈 최종문을 포함한다. 동일 `itemID`의 최종 원문과 저장 결과를 바이트 단위로 대조한다. | 누락·중복·순서 역전·늦은 부분 자막·빈 가설 잔존 0건. 번역 가능 최종문당 번역 요청 1회. 실음성 인식률은 별도 정답 자료가 있을 때만 평가한다. |
| 스피커 | 기본 출력, 지정 USB, 분리, 같은 UID의 새 ID 재연결, 발화 도중 수동 전환, 엔진 구성 변경을 한 실행 안에서 확인한다. | 안정 구간 추가 UID 조회 0회. 분리 시 기본 출력, 재연결 시 선택 복구. 잘못된 장치 재생·버퍼 중복 완료 0건. |
| 자원과 응답성 | 0–5분, 25–30분, 55–60분 구간의 메인 스레드 점유율, 50ms 초과 멈춤, RSS, 할당량, 콜백 수, 수신→표시 p50·p95·p99를 같은 방법으로 기록한다. | 진행 중 부분 콜백과 대기 가설 각각 최대 1개. 마지막 구간의 p95와 메인 스레드 점유율·RSS가 같은 입력의 기준보다 10% 이상 나빠지면 원인을 검토한다. |

- **단위·회귀 검사**는 변경안 한 건당 `swift test` 최대 6회다. 기준 검사, 실패 재현, 기준 벤치마크, 수정 후 집중 검사, 후보 벤치마크, 전체 직렬 검사 각 1회다. 실패와 필터 오지정도 횟수에 포함한다. 횟수를 소진하면 결과와 원인을 남기고 중단한다.
- **가속 벤치마크**는 위 6회에 포함한다. 각 빌드에서 예열 1회와 측정 3회로 고정한다. 시험 함수의 시간 제한은 6분, 모의 소켓 종료 제한은 60초다. 파일에는 원문·키·장치 UID를 남기지 않는다.
- **실시간 내구 시험**은 별도 검증 단계에서 기준과 후보 각 1회, 두 실행 합계 120분을 상한으로 한다. 오프라인 입력을 사용한다. 실기기 분리 시험은 기준과 후보 각각 한 번의 전환 순서로 제한한다. 실제 Mistral API 호출은 0회로 둔다. 잘못된 출력, 자막 손실, 중복 확정, 시간 초과가 발생하면 해당 시험을 즉시 중단하고 원인과 마지막 성공 지점을 남긴다.
- 의도적인 회귀 재현 외에 실패한 결과를 통과할 때까지 반복하지 않는다. 횟수는 검증 절차의 상한이며 앱의 음성 처리 횟수에는 적용하지 않는다.

### 재현 명령

```sh
swift test --no-parallel --filter 'SpeechOutputRoutingTests|TranslatedSpeechOutputCatchUpRateTests|MistralRealtimeTranscriberTests|MistralSessionTests|LongSessionCaptionPresentationTests'
AIRTRANSLATE_STREAM_BENCH=1 swift test --no-parallel --filter SpeechStreamingBenchmarks
swift test --no-parallel
```

벤치마크는 환경 변수를 켠 실행에서만 동작한다. 기본 전체 검사에서 선택형 벤치마크는 건너뛴다. 실시간 60분 시험은 별도의 계측과 재생 환경이 필요하다.
