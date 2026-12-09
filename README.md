# FixInfo · AI 文本修正工具

> 住在菜单栏里的 AI 写作助手 —— 选中文字，按下快捷键，即刻修正或润色。

**官网 / 落地页：** https://h-k-c.github.io/fixinfo/ （源码在 `docs/`）

---

## 简介

FixInfo 是一款 macOS 状态栏应用，让你在任意软件中通过全局热键一键调用大模型，对选中文本进行**语法修正**或**表达润色**。无需切换窗口，结果自动粘贴回原位置，极大提升写作效率。

支持 OpenAI、Anthropic、DeepSeek、通义千问、Kimi、智谱 AI、小米 MiMo、LM Studio、Ollama，以及任意兼容 OpenAI / Anthropic 协议的自定义接口。

## 演示

![使用演示](<img/录屏2026-05-12 09.53.08.gif>)

## 应用截图

### API 配置（云端模型 · 小米 MiMo）
![API 配置 - 云端模型](img/Snipaste_2026-05-12_09-46-58.png)

### 快捷键设置
![快捷键设置](img/Snipaste_2026-05-12_09-47-04.png)

### 提示词编辑
![提示词编辑](img/Snipaste_2026-05-12_09-47-09.png)

## 功能特性

- ⌨️ **全局热键** — `⌘L` 修正语法，`⌘P` 润色表达；热键支持自定义录制，按下即生效
- 🧠 **多 API 提供商** — 开箱支持 OpenAI · Anthropic · DeepSeek · 通义千问 · Kimi · 智谱 · MiMo · LM Studio · Ollama · 自定义接口
- 🔎 **模型列表自动拉取** — 点一下「获取模型」即可从接口拉出可用模型，不用手打模型名
- 🖥️ **菜单栏常驻** — 以状态栏图标运行，不占用 Dock 位置，随时可用
- 📋 **自动复制粘贴** — 自动读取选中文本 → 发送大模型 → 将结果粘贴回原位置，全程无感
- ✏️ **提示词可编辑** — 在 Prompts 面板自由修改 Fix / Polish 提示词，适应不同写作场景
- 🔌 **本地模型支持** — Ollama / LM Studio 模式无需 API Key，完全离线私有化运行
- 🔒 **API Key 安全存储** — 密钥经系统 Keychain 加密保存，不以明文写入磁盘
- 🚀 **开机自启** — 一键开启开机自动启动

## 使用说明

1. 启动应用后，菜单栏出现 FixInfo 图标
2. 点击图标 → `Settings...` 完成初次配置（API 提供商、Key、模型）
3. 在任意 App 中选中一段文字
4. 按 `⌘L` 修正语法 / `⌘P` 润色表达
5. 等待约 1–3 秒，处理结果自动粘贴到原位置

> **首次使用需授予辅助功能权限**（系统设置 → 隐私与安全性 → 辅助功能），应用在引导界面会提示并跳转。

## 支持的 API 提供商

| 提供商 | 是否需要 API Key | 默认接口地址 |
|--------|----------------|------------|
| 通义千问 | ✅ | `https://dashscope.aliyuncs.com/compatible-mode/v1` |
| DeepSeek | ✅ | `https://api.deepseek.com/v1` |
| Kimi | ✅ | `https://api.moonshot.cn/v1` |
| 智谱 AI | ✅ | `https://open.bigmodel.cn/api/paas/v4` |
| 小米 MiMo | ✅ | `https://api.xiaomimimo.com/v1` |
| OpenAI | ✅ | `https://api.openai.com/v1` |
| Anthropic | ✅ | `https://api.anthropic.com/v1` |
| LM Studio | ❌ 本地 | `http://localhost:1234/v1` |
| Ollama | ❌ 本地 | `http://localhost:11434/v1` |
| Custom | 可留空 | 自定义 |

> Custom 支持选择 **接口协议**（OpenAI 兼容 / Anthropic 兼容）与 **鉴权方式**（Bearer / `api-key` / `x-api-key` / 无鉴权），
> 并且可以通过「获取模型」按钮从接口的 `/models` 直接拉取可用模型列表。
> Base URL 会自动去重尾部斜杠，也可以直接粘贴完整的 `/chat/completions` 地址。

## 技术栈

| 层次 | 技术 |
|------|------|
| UI 框架 | SwiftUI + AppKit |
| 响应式 | Combine |
| 密钥存储 | Keychain Services |
| 权限 | macOS Accessibility API |
| 架构模式 | MVVM |
| 最低系统 | macOS 13.0 (Ventura)+ |

## 项目结构

```
fixinfo/
├── FixInfo/
│   ├── FixInfo.xcodeproj/        # Xcode 工程文件
│   └── FixInfo/
│       ├── FixInfoApp.swift       # 应用入口
│       ├── AppDelegate.swift      # 菜单栏图标与弹窗管理
│       ├── OnboardingView.swift   # 三步引导（权限 → API → 使用说明）
│       ├── PreferencesView.swift  # 设置窗口（API / 快捷键 / 提示词）
│       ├── APIClient.swift        # 多提供商 HTTP 请求封装
│       ├── APIProvider.swift      # 提供商枚举定义
│       ├── HotkeyManager.swift    # 全局热键注册与事件响应
│       ├── ClipboardManager.swift # 自动复制 / 粘贴逻辑
│       ├── PromptManager.swift    # 提示词存储与默认值
│       ├── SettingsManager.swift  # 用户偏好持久化（UserDefaults）
│       ├── KeychainHelper.swift   # Keychain 读写工具
│       └── LoadingOverlay.swift   # 处理中遮罩动画
└── img/                           # 截图与演示视频
```

## 构建与运行

### 前置要求

- macOS 13.0+（运行环境）
- macOS 14.0+（推荐开发环境）
- Xcode 15.0+
- Swift 5.9+

### 步骤

```bash
git clone https://github.com/yourusername/fixinfo.git
cd fixinfo/FixInfo
open FixInfo.xcodeproj
```

在 Xcode 中选择 **My Mac** 作为运行目标，按 `Cmd + R` 构建运行。

启动后应用将以图标形式出现在 macOS 菜单栏右侧。

## ⚠️ 首次打开提示"移到废纸篓"怎么办

由于本应用尚未经过 Apple 公证签名，macOS 首次打开时会弹出安全提示。**不要点"移到废纸篓"**，按以下步骤操作：

1. 点击弹窗中的**取消**关闭提示
2. 打开 **系统设置 → 隐私与安全性**
3. 向下滚动，找到"仍要打开"按钮并点击
4. 在随后弹出的确认框中点击**仍要打开**

之后正常启动即可，不需要每次都这样操作。

## 隐私说明

FixInfo 不收集任何用户数据，不内置遥测与统计。API Key 仅存储在本地系统 Keychain 中，网络请求仅发往用户自己配置的 API 端点。

---

## English

# FixInfo · AI Text Fixer for macOS

> An AI writing assistant that lives in your menu bar — select text, press a hotkey, get it fixed or polished instantly.

### Overview

FixInfo is a macOS status bar application that lets you invoke AI language models with a global hotkey from any application. It automatically reads your selected text, sends it to the configured model for **grammar fixing** or **style polishing**, and pastes the result back — all without switching windows.

Supports OpenAI, Anthropic, DeepSeek, Qwen, Kimi, Zhipu AI, Xiaomi MiMo, LM Studio, Ollama, and any OpenAI- or Anthropic-compatible custom endpoint.

### Demo

![Demo](<img/录屏2026-05-12 09.53.08.gif>)

### Screenshots

#### API Configuration (Cloud model · Xiaomi MiMo)
![API Config - Cloud](img/Snipaste_2026-05-12_09-46-58.png)

#### Hotkeys Settings
![Hotkeys](img/Snipaste_2026-05-12_09-47-04.png)

#### Prompt Editor
![Prompts](img/Snipaste_2026-05-12_09-47-09.png)

### Features

- ⌨️ **Global Hotkeys** — `⌘L` to fix grammar, `⌘P` to polish style; both are fully customizable with live key recording
- 🧠 **Multi-Provider API** — Built-in support for OpenAI · Anthropic · DeepSeek · Qwen · Kimi · Zhipu · MiMo · LM Studio · Ollama · Custom endpoints
- 🔎 **Model list fetch** — Pull the available models straight from the endpoint's `/models`, no typing model names by hand
- 🖥️ **Menu Bar Resident** — Runs as a status bar icon; no Dock presence, always accessible
- 📋 **Auto Copy-Paste** — Reads selected text → sends to AI → pastes result back, entirely hands-free
- ✏️ **Editable Prompts** — Customize Fix and Polish prompts in the Prompts panel to fit your writing style
- 🔌 **Local Model Support** — Ollama / LM Studio mode requires no API key; fully offline and private
- 🔒 **Secure Key Storage** — API keys are stored in the system Keychain, never written as plaintext
- 🚀 **Launch at Login** — One-click toggle to start FixInfo automatically on login

### How to Use

1. Launch the app — a FixInfo icon appears in the menu bar
2. Click the icon → **Settings...** to configure your API provider, key, and model
3. In any app, select a piece of text
4. Press `⌘L` to fix grammar / `⌘P` to polish style
5. Wait 1–3 seconds — the result is pasted back automatically

> **Accessibility permission required on first use.** Go to System Settings → Privacy & Security → Accessibility. The onboarding flow will guide you there automatically.

### Supported Providers

| Provider | API Key Required | Default Endpoint |
|----------|-----------------|------------------|
| Qwen | ✅ | `https://dashscope.aliyuncs.com/compatible-mode/v1` |
| DeepSeek | ✅ | `https://api.deepseek.com/v1` |
| Kimi | ✅ | `https://api.moonshot.cn/v1` |
| Zhipu AI | ✅ | `https://open.bigmodel.cn/api/paas/v4` |
| Xiaomi MiMo | ✅ | `https://api.xiaomimimo.com/v1` |
| OpenAI | ✅ | `https://api.openai.com/v1` |
| Anthropic | ✅ | `https://api.anthropic.com/v1` |
| LM Studio | ❌ Local | `http://localhost:1234/v1` |
| Ollama | ❌ Local | `http://localhost:11434/v1` |
| Custom | Optional | User-defined |

> Custom endpoints let you pick the **API protocol** (OpenAI-compatible / Anthropic-compatible)
> and **auth style** (Bearer / `api-key` / `x-api-key` / none), and can fetch the model list from `/models`.
> Trailing slashes are normalized, and full `/chat/completions` URLs are accepted as-is.

### Tech Stack

| Layer | Technology |
|-------|-----------|
| UI Framework | SwiftUI + AppKit |
| Reactive | Combine |
| Key Storage | Keychain Services |
| Permissions | macOS Accessibility API |
| Architecture | MVVM |
| Minimum OS | macOS 13.0 (Ventura)+ |

### Build & Run

**Requirements:** macOS 13.0+ (runtime), Xcode 15.0+

```bash
git clone https://github.com/yourusername/fixinfo.git
cd fixinfo/FixInfo
open FixInfo.xcodeproj
```

Select **My Mac** as the run target in Xcode and press `Cmd + R`.

Once launched, the FixInfo icon appears in the macOS menu bar.

### ⚠️ macOS says "Move to Trash" on first launch

Because this app is not notarized by Apple, macOS will show a security warning on first open. **Do not click "Move to Trash"** — follow these steps instead:

1. Click **Cancel** to dismiss the dialog
2. Open **System Settings → Privacy & Security**
3. Scroll down and click **Open Anyway**
4. Click **Open Anyway** again in the confirmation dialog

You only need to do this once.

### Privacy

FixInfo collects no user data and contains no analytics or telemetry. Your API key is stored locally in the system Keychain. Network requests are made exclusively to the API endpoint you configure.

### Contributing

Issues and Pull Requests are welcome!

### License

MIT
