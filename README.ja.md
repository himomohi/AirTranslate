<p align="center">
  <img src="docs/assets/airtranslate-readme-hero.png" alt="AirTranslate" width="720">
</p>

# AirTranslate

会議、動画、講義、インタビュー、配信向けのMac音声ライブ字幕と翻訳アプリ。

<p align="center">
  <a href="https://github.com/himomohi/AirTranslate/releases/latest/download/AirTranslate.dmg"><img alt="Download AirTranslate.dmg" src="https://img.shields.io/badge/Download-AirTranslate.dmg-2EA44F?style=for-the-badge&logo=apple&logoColor=white"></a>
  <a href="https://github.com/himomohi/AirTranslate/releases/latest"><img alt="Latest public release" src="https://img.shields.io/github/v/release/himomohi/AirTranslate?style=for-the-badge&label=Latest"></a>
  <a href="LICENSE"><img alt="License: Apache 2.0" src="https://img.shields.io/badge/License-Apache%202.0-blue?style=for-the-badge"></a>
</p>

<p align="center">
  <a href="README.md">English</a> ·
  <a href="README.ko.md">한국어</a> ·
  日本語 ·
  <a href="README.zh-CN.md">中文</a> ·
  <a href="CHANGELOG.md">変更履歴</a> ·
  <a href="docs/GETTING-STARTED.md">はじめに</a> ·
  <a href="THIRD_PARTY_NOTICES.md">モデルの出典とライセンス</a>
</p>

AirTranslateはMacで再生中の音声を取り込み、ライブで文字起こしし、翻訳ワークフローを選んだ場合は翻訳し、必要に応じて他のアプリの上にフローティング字幕を表示します。Apple Modeは引き続きローカル優先の標準ワークフローです。クラウドエンジンは任意で、対応するプロバイダーキーを設定すると利用できます。

## ダウンロード

最新リリース **v1.33.0** · [デモ動画を見る](https://github.com/himomohi/AirTranslate/blob/master/docs/assets/airtranslate-readme-demo.mp4)

> シンガポールの QwenCloud API キー（ワークスペース ID 不要）で動作する **Qwen-Audio-4** シリーズ 4 種（`qwen-audio-4-live`、`qwen-audio-4-asr-streaming`、`qwen-audio-4-asr`、`qwen-audio-4-tts`）を追加し、**設定 > 情報**に**ライセンスとモデル規約**画面（`THIRD_PARTY_NOTICES.md` 同梱）を新設しました。**Microsoft MAI** 商用 API と個人向け MAI Labs Web 体験版の区別、Public Preview の SLA 非対象、**EmbeddingGemma 2** 禁止使用ポリシーをアプリ内とドキュメントに明記し、Qwen ASR ストリーミングの動作改善と 4 言語 README のライセンス概要表を更新しました。

- [AirTranslate.dmgをダウンロード](https://github.com/himomohi/AirTranslate/releases/latest/download/AirTranslate.dmg)
- [AirTranslate-1.33.0.zipをダウンロード](https://github.com/himomohi/AirTranslate/releases/download/v1.33.0/AirTranslate-1.33.0.zip)
- [AirTranslate.dmg.sha256をダウンロード](https://github.com/himomohi/AirTranslate/releases/latest/download/AirTranslate.dmg.sha256)
- [AirTranslate 1.33.0 リリースノート](https://github.com/himomohi/AirTranslate/releases/tag/v1.33.0)
- [バージョン履歴を見る](Release/VERSION-HISTORY.md)

オープンソースのDMGとZIPはad-hoc署名で、Appleの公証を受けていません。初回起動がブロックされた場合は[インストールガイド](docs/GETTING-STARTED.md)を確認してください。DMGのハッシュは次のように確認できます。

```bash
shasum -a 256 AirTranslate.dmg
cat AirTranslate.dmg.sha256
```

## アプリのアップデート

メニューバーの **AirTranslate > アップデートを確認…** を選ぶか、左下のバージョンバッジをクリックします。待機中にアプリへ戻ったときは6時間ごとに自動再確認し、下部のステータスバッジで **アップデート可能・ダウンロード中・再起動の準備完了** を表示します。翻訳が停止し、確認する字幕がない場合は、**アップデートして再起動** を選びます。公式 DMG のサイズと SHA-256 を確認し、終了後にアプリを入れ替えて新版を1つだけ起動します。作業を続けるには **ダウンロードのみ** を選びます。途中で翻訳を開始したり字幕が表示されたりすると、手動で再起動するまで待機します。

更新後に macOS が再度許可を求める場合があります。証明書で署名されたアプリの署名が変わる場合は、現在のバージョンを維持するか、今回だけ更新するかを選べます。

再起動ボタンがない場合や読み取り専用の場所で実行している場合は、**インストーラーを開く** を選択します。AirTranslate を終了し、新しいアプリを「アプリケーション」に移動します。

## 実際のアプリ

| ミニマル Focus Stage & アイコンコンソール | 単一行 Engine Hub |
| :---: | :---: |
| ![AirTranslate workspace](docs/assets/airtranslate-workspace.jpg) | ![AirTranslate Engine Hub](docs/assets/airtranslate-engine-hub.png) |

AirTranslateは原文の文字起こしと翻訳文を1つのワークスペースに保ち、各アイコンにはホバーツールチップとVoiceOverラベルを備え、別のアプリの上にフローティング字幕を表示できます。

### アイコン一覧

| 操作要素 | 意味 |
| --- | --- |
| バージョンと更新バッジ | **AirTranslate > アップデートを確認…** または左下バッジから確認・ダウンロード・再起動準備を行います。 |
| Apple 字幕モード `∿ / ✨ / ⚡` | 波形アイコンで標準の**リアルタイム**に戻ります。高速字幕は短い区間で音声を認識します。品質優先は macOS 26.4 以降で利用できます。キャプチャ中の変更は次回から適用されます。 |
| 中央の準備状態カプセル | 色だけでなくアイコンと短いラベルで権限・使用エンジン（キー未設定時は `key.slash.fill`）・フローティング字幕の状態を表示（クリックで設定や切替） |
| プリセットドック (`Apple · Cohere · Gemini 4 · Transcribe`) | 1行ワンクリックのワークフロー切り替え |
| 下部コンソール (`▶`, `🔊 / 🎤`, `💬 / 〰`) | 開始/停止(`⌘↩`)、音声入力(`Mac音声 / マイク`)、出力(`翻訳 / 文字起こしのみ`) |
| Engine Hub (`⊞ · ✓ · 🖥 · ☁️`) | **利用可能** ではモデルのインストール状況、対応言語、プロバイダー設定を確認します。状態アイコンで詳細、下部で分単価を確認し、`🔑` からキーを設定できます。 |
| 上部の状態アイコン | プレビューを含む最初の原文と翻訳の表示時間、初回の翻訳待ち時間を確認します。未計測の値は — で示します。 |
| 字幕ボード (`↓ · 🗑 · 🔊`) | 表示中の字幕を保存、画面を消去（保存済み記録は維持）、確定した訳文を再再生。 |
| 設定 → オーディオ | 任意の**システム全体の音声キャプチャ（通話を含む）**（初期設定オフ）でFaceTimeやMacで応答したiPhone通話も取り込みます（AirTranslate自身の音は除外）。 |
| 設定 → 出力 | 翻訳音声を再生する**スピーカー**を選択できます（切断時は既定へ自動切り替え）。 |
| 設定 → 権限 | 実行中のアプリを Finder で表示し、音声が届いているか確認します。 |
| 設定 → 記録 | 1ページの発話数は標準の12件のほか、30件、60件、すべてから選べます。前の字幕を読んでから最新の字幕に戻れます。 |
| ライブラリ | 独立したウインドウの幅を狭めると編集欄が縦に並びます。**本文を含む** をオンにして保存済みの原文と訳文を検索し、選択した記録内で ⌘G を押すと次の一致箇所に移ります。 |
| フローティング字幕 | 映画を見るときは **翻訳** で訳文だけを、**原文 + 翻訳** で両方を表示できます。字幕の安定化を **標準** にすると、次の翻訳を待つ間も字幕が残ります。Apple のリアルタイムモードでは、スペースがあれば短い台詞が新しい字幕の上に2行まで残ります。 |

## 3ステップで開始

1. アプリをインストールして起動し、**設定 > 権限**のドラッグ＆ドロップガイド（または **Finder で表示**）から画面収録とシステムオーディオ録音を許可します（証明書署名されたローカルビルドは更新後も権限を維持します）。
2. 中央の3アイコン準備カプセルを確認し、言語ペアとApple Modeまたはプリセット／Engine Hubのエンジンを選択します。
3. **Start** アイコン(`▶` / `⌘↩`)を押し、Macの音声を再生するかマイクアイコン(`🎤`)を選んでメイン画面やフローティング字幕で読みます。

API連携エンジンは、**Settings > API Keys**でキーを設定すると利用できます。キー設定済みとはAirTranslateにローカルのプロバイダー設定があるという意味で、プロバイダーのアクセス権はセッション開始時に確認されます。

## 主な機能

- ScreenCaptureKitによるシステムオーディオ取り込みと、内蔵、Bluetooth、AirPodsマイク入力。
- Apple Mode は Apple Speech と Apple Translation を使用します。メイン画面で**リアルタイム**、**品質優先**、**高速字幕**を選べます。
- APIキー不要で同梱の`llama.cpp`ランタイムによりApple Speech字幕を端末内で翻訳する任意のローカル**Hy-MT3 1.8B・7B**および**Hy-MT2 1.8B**翻訳（設定 > 一般からモデルをダウンロード）。
- 翻訳なしで原文字幕だけを見る文字起こし専用モード。
- フローティング字幕、保存済み記録ライブラリ、任意の翻訳音声、ワンクリック言語入れ替え。
- VoiceOver は各字幕カードの原文と訳文を読み上げます。
- 3種類の背景（`フロストダーク`、`シネマダーク`、`透明`）、ホバーミニHUD、設定での5スタイル・フォント・色・幅・行間・順序・プレビュー・保存・リセットを備えたフローティング字幕。
- 記録ファイル保存はデフォルトでオフです。Application Supportに通常の`.txt`ファイルを残す場合は**Save Transcript Files**を有効にします。
- 英語、韓国語、日本語、簡体字中国語のアプリ言語。
- アイコン中心のミニマル Focus Stage（3アイコン準備状態カプセル、権限復旧**再起動**、1語プリセット4種）、SF Symbols ヘッダー・コンソール操作、**使用可能**アイコンフィルタと1分あたり料金表示を備えた単一行 Engine Hub。

## エンジン

| エンジン | 役割 | 必要なもの |
| --- | --- | --- |
| Apple Mode | デバイス上で文字起こしと翻訳を行います。標準はリアルタイムです。入力言語は手動で指定します。 | なし |
| Cohere Transcribe 2.0 (ローカル) | ライブ音声とローカルファイルを14言語で文字起こしします。韓国語・韓英混在発話に特化した **KoASR Nano 450M** も選択できます。ライブ入力言語は自動検出または手動で指定できます。高速字幕と確定字幕のみを選べ、ファイルのClean・Verbatimは個別に設定できます。ライブ字幕はAppleのオンデバイス翻訳に対応します。 入力言語を固定して高速字幕を使う場合、**仮訳** で安定した部分を先に訳せます。既定ではオフです。保存と読み上げには確定した訳文だけを使います。 | 設定 > 一般でモデルをダウンロード（APIキー不要）。[モデルとファイルのガイド](docs/cohere-transcribe-2.md) |
| Hy-MT (ローカル) | 同梱の`llama.cpp`ランタイムでApple Speech字幕を端末内で翻訳します（**Hy-MT3 1.8B / 7B**・**Hy-MT2 1.8B**）。 | 設定 > 一般でのモデルダウンロード（APIキー不要）。[ローカル翻訳ガイド](docs/hymt-local-translation.md) |
| OpenAI 音声 | リアルタイム翻訳（`gpt-realtime-translate`）、ストリーミング文字起こし（`gpt-live-transcribe`）、コミットターン文字起こし（`gpt-transcribe`、Semantic/Server VAD）を選べます。入力元別のノイズ低減、遅延設定、多言語自動検出、トピックプロンプト、キーワードチップに対応し、許可済みの診断コード・項目のみを表示してサーバー原文は隠します。 | OpenAI。[OpenAI Realtime ガイド](docs/openai-realtime.md) |
| Gemini Live | Gemini 4 Live Translate によるリアルタイム音声翻訳（標準でリアルタイム話者音声複製、設定でプリセット音声を選択可能）、または音声言語を自動検出する原文文字起こしモデルを選択できます。 原文の文字起こしには `gemini-transcribe-live-1` と利用者自身の Gemini API キーが必要です。 | Gemini |
| Meta Scribe | AirTranslate翻訳の前段にある、話者ラベル付き多言語文字起こしです。 | Meta |
| Azure MAI | 5 秒 REST チャンクの MAI-Transcribe-2 / **MAI-Transcribe-2.5**（Public Preview、65言語）、または中間字幕付き MAI-Transcribe-2-Streaming と Apple 翻訳。 | リソースキーとエンドポイント。ストリーミングには Foundry デプロイ名も必要 |
| Nari STT | Nari Qwen3-ASR原文文字起こしです。マイクまたはMac音声を使えます。 | Nari |
| Grok STT | マイクまたはMac音声をGrok Voice Transcribe 2.0で原文に文字起こしします。 | SpaceXAI (xAI) |
| Qwen LiveTranslate | Qwen3.8は専用のリアルタイム翻訳モデルです。**Qwen Audio 4 Live**とQwen Audio 3.1 Realtime Plus/Flashは翻訳指示を受ける全二重音声会話モデルです。**Qwen Audio 4 ASR Streaming**は153言語のリアルタイム文字起こしとApple翻訳連携に対応します。 | Alibaba CloudシンガポールのAPIキー。Qwen3.8のみワークスペースIDが必要 |
| Soniox | 60言語以上に対応する **`stt-rt-v6`** リアルタイム文字起こしおよびリアルタイム一方向翻訳。 | Soniox |
| Mistral Voxtral | 500ms未満の低遅延 **`voxtral-mini-transcribe-realtime-3-1`**（Public Preview、46言語）リアルタイム文字起こしと Apple / Hy-MT 翻訳連携。 | Mistral AI |

設定 > 一般のQwen音声ファイル文字起こしは、公開HTTPS音声URLから **Qwen Audio 4 ASR**（同期・最大5分・153言語）とQwen Audio 3.1 ASR Flash Filetrans（非同期・最大12時間/2GB）に対応します。翻訳音声出力では **Qwen Audio 4 TTS**（138言語）を選択できます。QwenCloudがURLから音声を取得し、ローカル音声ファイルはアップロードしません。

Grok STTを利用できます。初回選択は原文文字起こしで、自分のxAI APIキーを使用します。設定、言語処理、検証範囲は[Grok STTの説明](docs/grok-stt.md)をご確認ください。

Nari STTは任意のエンジンです。Nariの初回選択は原文文字起こしとして開始し、原文言語が利用できる場合はApple Translationで翻訳できます。Nariの現在のGA STTモデルIDはqwen3-asr-fastとqwen3-asrで、利用可否、利用制限、有料クレジット条件はNariのプロバイダー文書とアカウント状態に従います。詳細は[docs/nari-stt.md](docs/nari-stt.md)にまとめています。

Nariは韓国語を含む入力言語の手動選択と音声言語の自動検出に対応します。

Nariを新しく選択すると、Nariクレジットが必要なGA Fastモデルを使用します。保存済みのFree Public Betaモデルの選択は保持して開始をブロックし、有料モデルへ自動移行しません。設定 > 一般で課金の案内を確認し、GAモデルを明示的に選択するとNari STTを再開できます。

## フローティング字幕

フローティング字幕は、画面上に原文と翻訳を表示し、**フロストダーク**（標準）、**シネマダーク**、**透明**の背景スタイルを選べます。字幕がないときは何も表示せず、表示中の字幕にポインタを合わせるか `⌘⌥H` を押すか、**オーバーレイ操作を常に表示**を有効にすると、一時停止/再開、最新字幕のコピー（`⌘⌥K`）、表示モード切り替え、`A-`/`A+`文字サイズ変更、背景切り替え（`⌘⌥B`）、閉じる操作ができるキーボード対応ミニHUDが表示されます。設定・メイン画面・メニューバーからも操作でき、ドラッグなしで5つの位置プリセット・4方向移動ボタン・`⌘⌥`矢印キー・`⌘⌥0`リセットによる移動や、⌘⇧Cでの表示切替ができます。

標準・映画・講義・高コントラスト・明るい画面用の5つの文字スタイル、4種類のフォント、太さ・行間・影/縁取り・文字色・配置・行数・翻訳を上に表示する設定を用意しています。明暗のサンプル画面で実際の18–72ptサイズを確認し、録音せずにサンプル字幕を表示できます。幅と最前面表示は設定で変更でき、既存の外観および背景設定を保持します。

## Microsoft MAI 音声

Azure MAI で **MAI-Transcribe-2-Streaming** を選ぶと中間の原文字幕を表示します。API キー設定に Microsoft Foundry リソースのエンドポイント（`https://<resource>.services.ai.azure.com`）、同じリソースのキーとデプロイ名を入力してください。3 秒ごと、および一時停止・停止時に音声を確定し、確定テキストを Apple で翻訳します。5 秒 REST 単位の **MAI-Transcribe-2** と **MAI-Transcribe-2.5**（Public Preview、65言語）も選択できます。

翻訳音声出力で **MAI-Voice-2.1** または **MAI-Voice-2.1-Flash** を選び、**OpenRouter** キーを保存してください。翻訳先の言語と公開音声一覧に合う音声を使用します。韓国語に対応していますが、日本語は現在対応していません。音声生成には翻訳テキストのみを送信し、プロバイダー利用料金は別途発生します。[設定案内](docs/microsoft-mai-audio.md)。

Microsoft MAI モデルは、ご利用の Azure Speech / Microsoft Foundry または OpenRouter キーで呼び出す非公開の商用クラウド API です（個人向け MAI Labs Web 体験版ではありません）。Public Preview モデル（`MAI-Transcribe-2.5`、`MAI-Transcribe-2-Streaming`）には Azure Preview 規約により SLA が提供されません。全モデルのライセンス・規約は [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) に記載しています。

Azure キャプチャの停止時は、制限時間内で最後の確定翻訳を待ちます。空の Azure 最終結果は、メイン画面とフローティング字幕の仮テキストを消去します。

## APIキー

APIキー画面は、**OpenAI**、**Gemini**、**Meta**、**Azure**、**Nari**、**SpaceXAI (xAI)** · **Alibaba Cloud (Qwen)** · **Soniox** · **Mistral AI** · **OpenRouter** · **TypeSafe (Jev)**を1つのプロバイダー一覧で管理します。各行には、設定/準備状態、プロバイダーアイコン、キー管理コンソールへのリンク、設定済みキーがプロバイダー権限の検証を意味しないことを説明する情報ポップオーバーが表示されます。

キーはmacOS Keychainに保存されます。AirTranslateにはアカウントシステム、開発者運用の中継サーバー、ハードコードされたプロバイダーキーは含まれていません。

GeminiキーはGemini Liveと任意のGemini翻訳音声出力で共有します。Gemini TTSを選択しても、実アカウントの権限、課金、品質、遅延が検証済みであることは意味しません。

## プライバシー

- Cohereモデルは操作時にのみダウンロードし、音声と文字起こし結果はMac内で処理します。
- EmbeddingGemma 2 ファイル文字起こしは要求時のみモデルをダウンロードし、音声と結果をアップロードせず端末内で処理します。
- Apple ModeはmacOSフレームワークとApple管理の言語アセットを使います。
- GPT、Gemini、Meta、Azure、Nari、Grok、Qwen、Soniox、Mistralモードは、選択した機能に必要な音声またはテキストだけを、ユーザーのキーで該当プロバイダーへ直接送信します。Gemini TTSはユーザーがGemini音声モデルを選んだ後、安定した翻訳テキストだけを送信します。
- 保存済み記録は、ファイル保存を有効にした場合にだけMac上の通常のテキストファイルとして残ります。
- ライブラリではタイトルで記録を検索し、編集したり、Markdown またはプレーンテキストで書き出したりできます。編集中に別のアプリでファイルが変更されても下書きは保持されます。最新版を開くには、編集内容をコピーしてから記録を選び直してください。
- より詳しいプロバイダーと保存の説明は[Release/PRIVACY-NOTICE.md](Release/PRIVACY-NOTICE.md)を参照してください。

## 必要条件

- macOS 26.0以降
- 任意の EmbeddingGemma 2 ファイル文字起こし: Apple Silicon・macOS 27 以降
- ソースビルド用Swift 6.4以降
- システムオーディオ取り込みに対応したMac
- Apple SpeechとApple Translationフレームワークが利用できる環境
- 任意: OpenAI、Gemini、Meta、Azure Speech、Nari、xAI、Alibaba Cloud、Soniox、Mistral AIのプロバイダーキー

## ドキュメント

- [Getting Started](docs/GETTING-STARTED.md)
- [Development](docs/DEVELOPMENT.md)
- [OpenAI Realtime ガイド](docs/openai-realtime.md)
- [Hy-MT ローカル翻訳 (Hy-MT3 1.8B / 7B, Hy-MT2 1.8B)](docs/hymt-local-translation.md)
- [Soniox リアルタイム文字起こし・翻訳](docs/soniox-stt-translation.md)
- [Mistral Voxtral リアルタイム文字起こし](docs/mistral-voxtral-stt.md)
- [Nari STT notes](docs/nari-stt.md)
- [EmbeddingGemma 2 の手法とファイル文字起こし](docs/embeddinggemma-transcription.md)
- [変更履歴](CHANGELOG.md)
- [バージョン履歴](Release/VERSION-HISTORY.md)

<details>
<summary>ソースからビルド</summary>

```bash
./script/build_and_run.sh
./script/build_and_run.sh --verify
swift test
```

その他のコマンドは[docs/DEVELOPMENT.md](docs/DEVELOPMENT.md)にあります。

</details>

## コントリビュート

ユーザー向けのリリース履歴は[CHANGELOG.md](CHANGELOG.md)に保管します。READMEは過去のリリースノートを繰り返すのではなく、現在の製品、ダウンロード経路、プロバイダー境界を説明します。

## ライセンス

AirTranslateは[Apache License 2.0](LICENSE)で公開されています。著作権表記は[NOTICE](NOTICE)にあります。

| 区分 | モデル / コンポーネント | ライセンス・条件 |
| --- | --- | --- |
| **アプリ・同梱 OSS** | AirTranslate、`llama.cpp` b12317、`FluidAudio` / `eg2-transcribe` 改変コード | Apache-2.0 / MIT（`Contents/Resources/ThirdParty` 同梱） |
| **任意ダウンロードモデル** | `Hy-MT2/3`、`Cohere Transcribe 2.0`、`KoASR Nano 450M`（商用安全）、`EmbeddingGemma 2` | Apache-2.0（EmbeddingGemma 2 は Google [Gemma 禁止使用ポリシー](https://ai.google.dev/gemma/prohibited_use_policy)遵守が必要。アプリ非同梱） |
| **任意クラウド API（BYOK）** | **Microsoft MAI**（Azure Speech / Foundry / OpenRouter — 個人向け MAI Labs 体験版ではない、Preview は SLA なし）、OpenAI、Google Gemini、Meta、Nari、xAI、Alibaba Cloud Qwen（Qwen-Audio-4 含む）、Soniox、Mistral、TypeSafe Jev | 非公開の商用クラウド API。各自のキーで直接呼び出し（重み・共有キー非同梱） |

**責任範囲と免責:** AirTranslate の [Apache-2.0](LICENSE) ライセンス（第7条の無保証・第8条の責任制限を含む）は **AirTranslate のクライアントコードのみに適用**されます。BYOK クラウド API の接続や任意の外部モデル利用における商用・非商用の適格性確認、各プロバイダーの規約・禁止使用ポリシー遵守、話者同意の取得、および課金・法的責任は**利用者または導入組織**に帰属します。本記載は情報提供であり法的助言ではありません。

[モデルとオープンソースの出典](THIRD_PARTY_NOTICES.md)に、同梱の llama.cpp、FluidAudio と eg2-transcribe を基に変更したコード、任意ダウンロードの Hy-MT・Cohere・KoASR・EmbeddingGemma（Gemma 禁止使用ポリシーを含む）、および全クラウドプロバイダー（Microsoft MAI 商用 API・OpenAI・Google Gemini・Meta・Nari・xAI・Alibaba Cloud Qwen・Soniox・Mistral AI・TypeSafe Jev）の BYOK ライセンス・規約一覧を記載しています。クラウドモデルの重みはアプリに同梱されません。検証のみに使用した Whisper base.en などのツールも区別して掲載しています。

AirTranslateは独立したオープンソースプロジェクトであり、Apple、OpenAI、Google、Meta、Microsoft、Nari、SpaceXAI (xAI)、Alibaba Cloud、Soniox、Mistral AIとは提携していません。
