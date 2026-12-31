<p align="center">
  <img src="docs/assets/airtranslate-readme-hero.png" alt="AirTranslate" width="720">
</p>

# AirTranslate

面向会议、视频、课程、访谈和直播的 Mac 音频实时字幕与翻译应用。

<p align="center">
  <a href="https://github.com/himomohi/AirTranslate/releases/latest/download/AirTranslate.dmg"><img alt="Download AirTranslate.dmg" src="https://img.shields.io/badge/Download-AirTranslate.dmg-2EA44F?style=for-the-badge&logo=apple&logoColor=white"></a>
  <a href="https://github.com/himomohi/AirTranslate/releases/latest"><img alt="Latest public release" src="https://img.shields.io/github/v/release/himomohi/AirTranslate?style=for-the-badge&label=Latest"></a>
  <a href="LICENSE"><img alt="License: Apache 2.0" src="https://img.shields.io/badge/License-Apache%202.0-blue?style=for-the-badge"></a>
</p>

<p align="center">
  <a href="README.md">English</a> ·
  <a href="README.ko.md">한국어</a> ·
  <a href="README.ja.md">日本語</a> ·
  中文 ·
  <a href="CHANGELOG.md">更新日志</a> ·
  <a href="docs/GETTING-STARTED.md">入门指南</a> ·
  <a href="THIRD_PARTY_NOTICES.md">模型来源与许可</a>
</p>

AirTranslate 会捕获 Mac 正在播放的音频，实时转写；当你选择翻译流程时，它会进行翻译，并可将字幕悬浮在其他应用上方。Apple Mode 仍然是默认的本地优先流程。云端引擎为可选项，配置对应提供方密钥后即可使用。

## 下载

最新版本 **v1.33.0** · [观看演示视频](https://github.com/himomohi/AirTranslate/blob/master/docs/assets/airtranslate-readme-demo.mp4)

> 新增 **Qwen-Audio-4** 系列四款模型（`qwen-audio-4-live`、`qwen-audio-4-asr-streaming`、`qwen-audio-4-asr`、`qwen-audio-4-tts`，使用新加坡 QwenCloud API 密钥，无需工作空间 ID），在**设置 > 信息**中新增**许可证与模型条款**页面（应用包内置 `THIRD_PARTY_NOTICES.md`）。同时明确区分 **Microsoft MAI** 商用 API 与仅限个人的 MAI Labs 网页体验版、Public Preview 无 SLA 及 **EmbeddingGemma 2** 禁止使用政策，修复 Qwen ASR 流式转写切换边界并完善四语言 README 许可证概览表。

- [下载 AirTranslate.dmg](https://github.com/himomohi/AirTranslate/releases/latest/download/AirTranslate.dmg)
- [下载 AirTranslate-1.33.0.zip](https://github.com/himomohi/AirTranslate/releases/download/v1.33.0/AirTranslate-1.33.0.zip)
- [下载 AirTranslate.dmg.sha256](https://github.com/himomohi/AirTranslate/releases/latest/download/AirTranslate.dmg.sha256)
- [AirTranslate 1.33.0 发布说明](https://github.com/himomohi/AirTranslate/releases/tag/v1.33.0)
- [查看版本历史](Release/VERSION-HISTORY.md)

开源 DMG 和 ZIP 使用 ad-hoc 签名，尚未经过 Apple 公证。若首次启动被阻止，请参阅[安装指南](docs/GETTING-STARTED.md)。可用以下命令检查 DMG 哈希：

```bash
shasum -a 256 AirTranslate.dmg
cat AirTranslate.dmg.sha256
```

## 应用更新

在菜单栏选择 **AirTranslate > 检查更新…**，或点击左下角的版本徽章。长期运行时回到空闲窗口也会每 6 小时自动复查，并通过底部状态胶囊显示 **可更新 · 正在下载 · 重启以更新**。翻译已停止且没有需要查看的字幕时，选择 **更新并重新启动**。应用会下载官方 DMG，核对大小和 SHA-256，退出后替换应用，再只启动一个实例。要继续工作，请选择 **仅下载**。如果下载过程中开始翻译或出现字幕，应用将等待你手动重新启动。

更新后 macOS 可能会再次请求权限。如果使用证书签名的应用更换了签名身份，你可以保留当前版本，也可以只确认本次更新。

如果没有重新启动按钮，或应用位于只读位置，请选择 **打开安装文件**。退出 AirTranslate，然后将新应用拖入「应用程序」文件夹。

## 真实应用

| 极简 Focus Stage 与图标控制台 | 单行 Engine Hub |
| :---: | :---: |
| ![AirTranslate workspace](docs/assets/airtranslate-workspace.jpg) | ![AirTranslate Engine Hub](docs/assets/airtranslate-engine-hub.png) |

AirTranslate 在一个工作区中保留原文转写和译文，每个图标控件都带有悬停提示和 VoiceOver 标签，并支持在其他应用上方固定悬浮字幕。

### 界面图标一览

| 控件位置 | 说明 |
| --- | --- |
| 版本号与更新胶囊 | 通过 **AirTranslate > 检查更新…** 或左下角胶囊检查更新、查看下载进度或准备重启。 |
| Apple 字幕模式 `∿ / ✨ / ⚡` | 点击波形图标可返回默认的**实时**模式。快速字幕按较短的语音片段识别。质量优先需要 macOS 26.4 或更高版本。采集期间的更改将在下次采集时生效。 |
| 中央就绪状态胶囊 | 通过图标与简短文字标签（缺密钥时显示 `key.slash.fill`）呈现音频权限、当前引擎与悬浮字幕状态，不仅依赖颜色（点击直达设置或开关） |
| 预设栏 (`Apple · Cohere · Gemini 4 · Transcribe`) | 单行一键工作流切换 |
| 底部控制台 (`▶`, `🔊 / 🎤`, `💬 / 〰`) | 开始/停止(`⌘↩`)、音频输入(`Mac 音频 / 麦克风`)、输出(`翻译 / 仅转写`) |
| 引擎中心 (`⊞ · ✓ · 🖥 · ☁️`) | **可用** 筛选会检查模型安装状态、语言支持和提供方配置。可查看状态图标、每分钟费用，或通过 `🔑` 设置密钥。 |
| 顶栏状态图标 | 查看首次原文和译文的显示时间（含预览）以及首次翻译排队时间。未测量时显示 —。 |
| 字幕面板 (`↓ · 🗑 · 🔊`) | 保存当前字幕、清空屏幕（保留已保存记录）或重新播放已确认的译文。 |
| 设置 → 音频 | 可选的**全系统音频捕获（含通话）**（默认关闭）可捕获 FaceTime 与在 Mac 上接听的 iPhone 通话（排除 AirTranslate 自身声音）。 |
| 设置 → 输出 | 可为翻译语音选择**扬声器**输出设备（断开时自动回退到系统默认）。 |
| 设置 → 权限 | 在访达中定位正在运行的应用，检查是否收到音频信号。 |
| 设置 → 记录 | 每页默认显示 12 条发言，也可选择 30 条、60 条或全部。可浏览之前的字幕并跳回最新位置。 |
| 资料库 | 缩窄独立窗口时，两个编辑区上下排列。启用 **包括正文** 可搜索已保存的原文和译文，在选中的记录内按 ⌘G 可跳至下一处匹配。 |
| 悬浮字幕 | 看电影时，选择 **译文** 只显示翻译，选择 **原文 + 译文** 同时显示两种语言。字幕稳定设为 **均衡** 时，等待下一句翻译期间会保留当前字幕。使用 Apple 实时模式时，如果空间足够，新字幕上方还能保留两行简短的对话。 |

## 3 步开始

1. 安装应用并启动你要使用的副本，在**设置 > 权限**中使用拖放引导（或**在访达中显示**）允许屏幕录制和系统音频录制权限（本地证书签名构建在更新后可保留权限）。
2. 查看中央 3 图标就绪胶囊，选好源语言与目标语言，并选择 Apple Mode 或预设/引擎中心内的引擎。
3. 点击 **Start** 图标(`▶` / `⌘↩`)，播放 Mac 音频或切换麦克风图标(`🎤`)，在主工作区或悬浮字幕窗查看结果。

API 驱动的引擎在 **Settings > API Keys** 中配置密钥后即可使用。“已配置密钥”表示 AirTranslate 有本地提供方设置；服务访问权限会在开始会话时检查。

## 核心功能

- 通过 ScreenCaptureKit 捕获系统音频，并支持内置、Bluetooth、AirPods 麦克风输入。
- Apple Mode 使用 Apple Speech 和 Apple Translation。可在主窗口选择**实时**、**质量优先**或**快速字幕**。
- 可选本地 **Hy-MT3 1.8B、7B** 与 **Hy-MT2 1.8B** 翻译（在设置 > 通用中下载模型），无需 API 密钥即可通过内置 `llama.cpp` 运行时在本地翻译 Apple Speech 字幕。
- 无需翻译时可使用只显示原文字幕的转写模式。
- 悬浮字幕、已保存记录库、可选译文朗读和一键切换语言方向。
- VoiceOver 会朗读每张字幕卡片的原文和译文。
- 支持三种背景（`磨砂深色`、`影院深色`、`透明`）、悬停迷你控制栏，以及设置中的五种样式、字体、颜色、宽度、行距、顺序、预览、保存和重置的悬浮字幕。
- 记录文件保存默认关闭。需要在 Application Support 中保存普通 `.txt` 文件时，请开启 **Save Transcript Files**。
- 英语、韩语、日语和简体中文应用语言。
- 以图标为核心的极简 Focus Stage（3图标就绪状态胶囊、权限恢复**重新启动**、单行预设 4 项）、SF Symbols 顶栏与控制台开关，以及带**可用**图标筛选器和每分钟费用汇总的单行引擎中心。

## 引擎

| 引擎 | 作用 | 需要 |
| --- | --- | --- |
| Apple Mode | 在设备上转写和翻译。默认为实时模式，请手动指定输入语言。 | 无 |
| Cohere Transcribe 2.0（本地） | 支持 14 种语言的实时音频和本地文件转写，并可选用针对韩语及韩英混说优化的 **KoASR Nano 450M**。实时输入语言可自动检测或手动选择。可选择快速字幕或仅显示最终字幕，文件转写可单独设置 Clean 或 Verbatim。实时字幕支持 Apple 设备端翻译。 使用固定输入语言和快速字幕时，可开启 **翻译预览** 提前翻译稳定的片段。此功能默认关闭，仅保存和朗读已确认的译文。 | 在设置 > 通用中下载模型（无需 API 密钥）。[模型与文件转写指南](docs/cohere-transcribe-2.md) |
| Hy-MT（本地） | 通过内置 `llama.cpp` 运行时在本地翻译 Apple Speech 字幕（**Hy-MT3 1.8B / 7B** 与 **Hy-MT2 1.8B**）。 | 在设置 > 通用中下载模型（无需 API 密钥）。[本地翻译指南](docs/hymt-local-translation.md) |
| OpenAI 语音 | 可选择实时翻译（`gpt-realtime-translate`）、流式转写（`gpt-live-transcribe`）或提交轮次转写（`gpt-transcribe`，支持 Semantic/Server VAD）。支持按输入源自动调整降噪、流式延迟、多语言自动检测、主题提示词与关键词标签，并仅显示白名单内的错误代码和参数名，隐藏服务器原始消息。 | OpenAI。[OpenAI 实时指南](docs/openai-realtime.md) |
| Gemini Live | 使用 Gemini 4 Live Translate 进行实时语音翻译（默认实时说话人声音复刻，可在设置中选择预设语音），或选择支持自动语音语言检测的原文转写模型。 源语音转写使用 `gemini-transcribe-live-1`，需要用户自备 Gemini API 密钥。 | Gemini |
| Meta Scribe | 在 AirTranslate 翻译前生成带说话人标签的多语言转写。 | Meta |
| Azure MAI | 5 秒 REST 分段 MAI-Transcribe-2 或 **MAI-Transcribe-2.5**（Public Preview，65 种语言），或提供中间字幕的 MAI-Transcribe-2-Streaming，并使用 Apple 翻译。 | 资源密钥和终结点；流式转写还需要 Foundry 部署名称 |
| Nari STT | Nari Qwen3-ASR 原文转写，可使用麦克风或 Mac 音频。 | Nari |
| Grok STT | 使用 Grok Voice Transcribe 2.0 转写麦克风或 Mac 音频的原文。 | SpaceXAI (xAI) |
| Qwen LiveTranslate | Qwen3.8 是专用实时翻译模型。**Qwen Audio 4 Live** 与 Qwen Audio 3.1 Realtime Plus/Flash 是接收翻译指令的全双工实时语音对话模型。**Qwen Audio 4 ASR Streaming** 支持 153 种语言实时转写并可联动 Apple 翻译。 | 阿里云新加坡 API 密钥；仅 Qwen3.8 需要工作空间 ID |
| Soniox | 支持 60 多种语言的 **`stt-rt-v6`** 实时转写与句中实时单向翻译。 | Soniox |
| Mistral Voxtral | 低于 500 毫秒延迟的 **`voxtral-mini-transcribe-realtime-3-1`**（Public Preview，46 种语言）实时原文转写，并配合 Apple / Hy-MT 翻译。 | Mistral AI |

设置 > 通用中的 Qwen 音频文件转写支持从公开 HTTPS 音频 URL 调用 **Qwen Audio 4 ASR**（同步、最长 5 分钟、153 种语言）和 Qwen Audio 3.1 ASR Flash Filetrans（异步、最长 12 小时/2 GB）。译文语音输出中可选 **Qwen Audio 4 TTS**（138 种语言）。QwenCloud 会从 URL 获取音频，此流程不上传本地音频文件。

Grok STT 可用。首次选择会以原文转写开始，并使用你自己的 xAI API 密钥。设置、语言处理及验证范围请参阅 [Grok STT 说明](docs/grok-stt.md)。

Nari STT 是可选引擎。首次选择 Nari 会以原文转写开始；当源语言可用时，可通过 Apple Translation 翻译。Nari 当前 GA STT 模型 ID 为 qwen3-asr-fast 和 qwen3-asr；可用性、使用限制和付费额度条件以 Nari 提供方文档及账号状态为准，并记录在 [docs/nari-stt.md](docs/nari-stt.md)。

Nari 支持手动选择输入语言及自动检测语音语言，包括韩语。

新选择 Nari 时会使用需要 Nari 额度的 GA Fast 模型。已保存的 Free Public Beta 模型选择会保留，但无法启动，也不会自动切换到付费模型。请在设置 > 通用中查看计费提示，然后主动选择 GA 模型以重新启动 Nari STT。

## 悬浮字幕

悬浮字幕会在画面上显示原文和译文，并可选择**磨砂深色**（默认）、**影院深色**或**透明**背景样式。没有字幕时不显示任何内容；将指针悬停在可见字幕上、按 `⌘⌥H` 或开启**始终显示悬浮窗控件**，会显示支持键盘焦点的迷你悬浮控制栏，可进行暂停/继续、复制最新字幕（`⌘⌥K`）、切换显示模式、`A-`/`A+` 调整字号、切换背景（`⌘⌥B`）和关闭操作。也可在设置、主界面或菜单栏中控制，支持无需拖动的 5 个位置预设、四方向微调按钮、`⌘⌥` 方向键与 `⌘⌥0` 重置位置，以及使用 ⌘⇧C 显示或隐藏字幕。

提供日常、影院、讲座、高对比度和明亮画面五种文字样式，以及四种字体、字重、行距、阴影/描边、文字颜色、对齐、行数和译文置顶选项。预览可在明暗示例画面中显示实际18–72pt字号，也可在不录音的情况下显示示例字幕。在设置中调整宽度、置顶状态与背景样式，并保留既有外观偏好。

## Microsoft MAI 音频

在 Azure MAI 中选择 **MAI-Transcribe-2-Streaming** 可显示中间原文字幕。请在 API 密钥设置中输入 Microsoft Foundry 资源终结点（`https://<resource>.services.ai.azure.com`）、该资源的密钥和部署名称。每 3 秒以及暂停或停止时提交音频，最终文本由 Apple 翻译。5 秒 REST 分段 **MAI-Transcribe-2** 和 **MAI-Transcribe-2.5**（Public Preview，65 种语言）仍可选择。

在译文语音输出中选择 **MAI-Voice-2.1** 或 **MAI-Voice-2.1-Flash**，并保存 **OpenRouter** 密钥。语音会匹配目标语言和公开语音列表。支持韩语，目前不支持日语。语音生成仅发送译文文本，提供方费用另行计费。[设置指南](docs/microsoft-mai-audio.md)。

Microsoft MAI 模型是通过您自己的 Azure Speech / Microsoft Foundry 或 OpenRouter 密钥调用的闭源商用云端 API（并非仅限个人非商用的 MAI Labs 网页体验版）。Public Preview 模型（`MAI-Transcribe-2.5`、`MAI-Transcribe-2-Streaming`）按 Azure Preview 条款不提供 SLA。完整模型许可证与条款请参见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。

停止 Azure 捕获时，会在限定时间内等待最后的最终译文。空的 Azure 最终结果会清除主工作区和悬浮字幕中的临时文本。

## API 密钥

API 密钥页面通过一个提供方列表管理 **OpenAI**、**Gemini**、**Meta**、**Azure**、**Nari**、**SpaceXAI (xAI)** · **Alibaba Cloud (Qwen)** · **Soniox** · **Mistral AI** · **OpenRouter** · **TypeSafe (Jev)**。每行会显示配置/准备状态、提供方图标、密钥控制台链接，以及说明“已配置密钥并不代表提供方授权已验证”的信息弹窗。

密钥保存在 macOS 钥匙串中。AirTranslate 不包含账号系统、开发者运营的中继服务器，也不包含硬编码的提供方密钥。

Gemini 密钥由 Gemini Live 和可选的 Gemini 译文语音输出共用。选择 Gemini TTS 并不表示真实账号权限、计费、质量或延迟已经过验证。

## 隐私

- Cohere 仅在用户请求时下载模型，音频与转写文本留在 Mac 本机。
- EmbeddingGemma 2 文件转写仅在请求时下载模型，音频和结果在本机处理且不上传。
- Apple Mode 使用 macOS 框架和 Apple 管理的语言资源。
- GPT、Gemini、Meta、Azure、Nari、Grok、Qwen、Soniox 和 Mistral 模式只会把所选功能需要的音频或文本，使用你的密钥直接发送给对应提供方。Gemini TTS 仅在你选择 Gemini 语音模型后发送稳定的译文文本。
- 只有开启文件保存后，已保存记录才会作为普通文本文件留在你的 Mac 上。
- 在记录库中可按标题搜索记录、编辑内容，或将记录导出为 Markdown 或纯文本。如果在编辑期间其他应用修改了文件，AirTranslate 会保留草稿。请先复制编辑内容，再重新选择记录以载入最新文件。
- 更长的提供方和存储说明见 [Release/PRIVACY-NOTICE.md](Release/PRIVACY-NOTICE.md)。

## 要求

- macOS 26.0 或更高版本
- 可选 EmbeddingGemma 2 文件转写：Apple Silicon 和 macOS 27 或更高版本
- 源码构建需要 Swift 6.4 或更高版本
- 支持系统音频捕获的 Mac
- 可使用 Apple Speech 和 Apple Translation 框架
- 可选：OpenAI、Gemini、Meta、Azure Speech、Nari、xAI、阿里云、Soniox 或 Mistral AI 提供方密钥

## 文档

- [Getting Started](docs/GETTING-STARTED.md)
- [Development](docs/DEVELOPMENT.md)
- [OpenAI 实时指南](docs/openai-realtime.md)
- [Hy-MT 本地翻译 (Hy-MT3 1.8B / 7B, Hy-MT2 1.8B)](docs/hymt-local-translation.md)
- [Soniox 实时转写与翻译](docs/soniox-stt-translation.md)
- [Mistral Voxtral 实时转写](docs/mistral-voxtral-stt.md)
- [Nari STT notes](docs/nari-stt.md)
- [EmbeddingGemma 2 方法与文件转写](docs/embeddinggemma-transcription.md)
- [更新日志](CHANGELOG.md)
- [版本历史](Release/VERSION-HISTORY.md)

<details>
<summary>从源码构建</summary>

```bash
./script/build_and_run.sh
./script/build_and_run.sh --verify
swift test
```

更多命令见 [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md)。

</details>

## 贡献

面向用户的发布历史保存在 [CHANGELOG.md](CHANGELOG.md)。README 应说明当前产品、下载路径和提供方边界，而不是重复所有过去的发布说明。

## 许可证

AirTranslate 以 [Apache License 2.0](LICENSE) 发布。版权归属见 [NOTICE](NOTICE)。

| 类别 | 模型 / 组件 | 许可证与条款 |
| --- | --- | --- |
| **应用与随附开源** | AirTranslate、`llama.cpp` b12317、改编的 `FluidAudio` / `eg2-transcribe` | Apache-2.0 / MIT（随 `Contents/Resources/ThirdParty` 提供） |
| **可选端侧下载模型** | `Hy-MT2/3`、`Cohere Transcribe 2.0`、`KoASR Nano 450M`（可商用）、`EmbeddingGemma 2` | Apache-2.0（EmbeddingGemma 2 须遵守 Google [Gemma 禁止使用政策](https://ai.google.dev/gemma/prohibited_use_policy)；按需下载，不随包分发） |
| **可选云端 API（BYOK）** | **Microsoft MAI**（Azure Speech / Foundry / OpenRouter — 非个人用 MAI Labs 体验版，Preview 无 SLA）、OpenAI、Google Gemini、Meta、Nari、xAI、阿里云 Qwen（含 Qwen-Audio-4）、Soniox、Mistral、TypeSafe Jev | 闭源商用云端 API，使用个人密钥直连（不打包权重或共享密钥） |

**责任归属与免责声明：** AirTranslate 的 [Apache-2.0](LICENSE) 协议（含第 7 条免责声明与第 8 条责任限制）**仅适用于 AirTranslate 客户端源代码**。用户或部署组织在连接自有密钥（BYOK）云端 API 或下载可选第三方模型时，需自行负责核实商用/非商用资格、遵守各提供商最新条款与禁止使用政策、取得说话人同意并承担 API 费用与合规责任。本说明仅供参考，不构成法律意见。

[模型与开源项目来源](THIRD_PARTY_NOTICES.md)列出了应用内置的 llama.cpp、改编自 FluidAudio 和 eg2-transcribe 的代码、可选下载的 Hy-MT、Cohere、KoASR 与 EmbeddingGemma（含 Gemma 禁止使用政策），以及全部云端提供商（Microsoft MAI 商用 API、OpenAI、Google Gemini、Meta、Nari、xAI、阿里云 Qwen、Soniox、Mistral AI、TypeSafe Jev）的 BYOK 许可证与条款表。应用不打包任何云端模型权重。仅用于验证的 Whisper base.en 等工具单独列出。

AirTranslate 是独立开源项目，与 Apple、OpenAI、Google、Meta、Microsoft、Nari、SpaceXAI (xAI)、阿里云、Soniox 或 Mistral AI 没有关联。
