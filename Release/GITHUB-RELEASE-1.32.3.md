# AirTranslate 1.32.3

**EN** · Fixes [#39](https://github.com/himomohi/AirTranslate/issues/39): update checks now send proper GitHub API headers (`User-Agent` and `X-GitHub-Api-Version`) and fall back to the verified `github.com/himomohi/AirTranslate/releases/latest` redirect when `api.github.com` fails (such as shared VPN/Shadowrocket exit IPs hitting API rate limits or transient network errors). Fallback results link directly to the official GitHub release notes without skipping installer verification.

**KO** · [#39](https://github.com/himomohi/AirTranslate/issues/39) 수정: 업데이트 확인 시 GitHub API 필수 헤더(`User-Agent`, `X-GitHub-Api-Version`)를 전송하고, 공유 VPN(Shadowrocket 등) 환경에서 `api.github.com` 호출이 실패하거나 요청 한도(403/429)에 걸릴 경우 `github.com/himomohi/AirTranslate/releases/latest` 리다이렉트 헤더로 안전하게 재확인합니다. 폴백 경로는 설치 파일 검증을 건너뛰지 않고 공식 GitHub 릴리즈 노트로 안내합니다.

**JA** · [#39](https://github.com/himomohi/AirTranslate/issues/39) を修正しました。アップデート確認時に GitHub API ヘッダー（`User-Agent` / `X-GitHub-Api-Version`）を送信し、VPN（Shadowrocket など）経由で `api.github.com` の制限（403/429）や一時的なエラーが発生した場合は、`github.com/himomohi/AirTranslate/releases/latest` のリダイレクト先から安全に最新バージョンを確認します。

**ZH-CN** · 修复 [#39](https://github.com/himomohi/AirTranslate/issues/39)：检查更新时发送规范的 GitHub API 请求头（`User-Agent`、`X-GitHub-Api-Version`），并在通过 VPN（如 Shadowrocket）访问 `api.github.com` 遇到限流（403/429）或临时网络错误时，安全回退到 `github.com/himomohi/AirTranslate/releases/latest` 重定向地址以检测最新版本。回退路径不会跳过安装包校验，直接引导至官方发布页下载。

## Install and update · 설치 및 업데이트

Use **AirTranslate → Check for Updates…** or download the DMG. Requires Apple Silicon and macOS 26 or later. This open-source build is ad-hoc signed and has not been notarized by Apple. See the [installation guide](https://github.com/himomohi/AirTranslate/blob/v1.32.3/docs/GETTING-STARTED.md).

**AirTranslate → 업데이트 확인…** 또는 아래 DMG를 이용하세요. Apple Silicon 및 macOS 26 이상이 필요합니다. 이 오픈소스 빌드는 임시 서명 방식이며 Apple 공증을 받지 않았습니다.

- [AirTranslate 1.32.3 DMG](https://github.com/himomohi/AirTranslate/releases/download/v1.32.3/AirTranslate-1.32.3.dmg) · [SHA-256](https://github.com/himomohi/AirTranslate/releases/download/v1.32.3/AirTranslate-1.32.3.dmg.sha256)
- [AirTranslate 1.32.3 ZIP](https://github.com/himomohi/AirTranslate/releases/download/v1.32.3/AirTranslate-1.32.3.zip)
- [Changes since 1.32.2](https://github.com/himomohi/AirTranslate/compare/v1.32.2...v1.32.3)

Version **1.32.3 / build 1323**.
