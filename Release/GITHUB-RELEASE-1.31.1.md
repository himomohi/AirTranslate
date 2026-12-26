# AirTranslate 1.31.1

**Hotfix release eliminating continuous CPU usage in Settings > Permissions.** Update directly via **AirTranslate > Check for Updates…** or the bottom-left version badge, or [download the DMG](https://github.com/himomohi/AirTranslate/releases/download/v1.31.1/AirTranslate-1.31.1.dmg).

## Fixed

- **Continuous CPU/layout storm in Screen Recording permission guide (`ScreenRecordingDragDropGuideView`):**
  - Replaced the continuous `TimelineView(.animation(minimumInterval: 0.08))` loop on the directional connector with a static dashed arrow (highlights on active drag) and replaced both `ViewThatFits(in: .horizontal)` wrappers with direct `HStack` layouts to stop repeated `NSHostingView.layout()` / `SizeFittingLayoutComputer` cycles.
  - Added `@MainActor` `iconCache` for `NSWorkspace.shared.icon(forFile:)`, guarded `AppBundleDragSourceView.updateNSView` against unchanged bundle URLs, and guarded `NativeBundleDragView.updateTrackingAreas()` with `lastTrackingBounds`.
- **Cached code-signing inspection & guarded permission refreshes (`AppSigningStatus`, `SettingsView`):**
  - Cached `AppSigningStatus.current()` once per process so `Security.framework` inspection does not repeat on view updates.
  - Guarded `SettingsView.refreshPermissionStatuses()` to update `@State` only when a permission status actually changes.
- **Measured impact (guide expanded, live macOS app):**
  - `ps` CPU: **`22.1%` → `0.0%`**
  - `top` CPU: **`13.6%` → `0.1%`**
  - Active threads: **`9` → `4`**
  - `sample` layout-storm frames: **`0`**
- **Regression coverage:** Added `AppSigningStatusTests.currentStatusIsCachedAndDeterministic()`.

## 한국어 안내

**설정 > 권한 화면에서 발생하던 CPU·레이아웃 폭주를 해결한 `1.31.1` 핫픽스입니다.** 메뉴 막대의 **AirTranslate > 업데이트 확인…** 또는 왼쪽 아래 버전 배지에서 바로 업데이트할 수 있습니다.

- **권한 안내 CPU 폭주 수정 (`ScreenRecordingDragDropGuideView`)**: 0.08초마다 재렌더링되던 `TimelineView` 애니메이션과 `ViewThatFits` 래퍼 2곳을 제거해 반복적인 `NSHostingView.layout()` 루프를 차단했습니다(드래그 시 점선 화살표 강조는 유지). `NSWorkspace` 앱 아이콘 캐시, `updateNSView` 중복 대입 방지, `updateTrackingAreas()` 바운드 가드도 추가했습니다.
- **서명 상태 캐시 및 권한 갱신 가드 (`AppSigningStatus`, `SettingsView`)**: `AppSigningStatus.current()`를 프로세스당 1회 캐시하고, `refreshPermissionStatuses()`가 실제 상태가 바뀔 때만 `@State`를 갱신하도록 수정했습니다.
- **실측 개선(권한 안내 펼침 상태)**: `ps` CPU **`22.1% → 0.0%`**, `top` CPU **`13.6% → 0.1%`**, 스레드 **`9 → 4`**, `sample` 레이아웃 폭주 프레임 **`0`**.

## Downloads

Requires macOS 26 or later. This open-source build is ad-hoc signed and has not been notarized by Apple. macOS may ask for approval or permissions again after an update. See the [installation guide](https://github.com/himomohi/AirTranslate/blob/master/docs/GETTING-STARTED.md).

- [Latest stable DMG](https://github.com/himomohi/AirTranslate/releases/latest/download/AirTranslate.dmg)
- [AirTranslate 1.31.1 DMG](https://github.com/himomohi/AirTranslate/releases/download/v1.31.1/AirTranslate-1.31.1.dmg)
- [AirTranslate 1.31.1 ZIP](https://github.com/himomohi/AirTranslate/releases/download/v1.31.1/AirTranslate-1.31.1.zip)
- [Version 1.31.1 release](https://github.com/himomohi/AirTranslate/releases/tag/v1.31.1)
- [AirTranslate repository](https://github.com/himomohi/AirTranslate)

Version **1.31.1 / build 1311**.
