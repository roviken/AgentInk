[English](README.md) · [简体中文](README.zh-CN.md) · [繁體中文](README.zh-TW.md)

<p align="center">
  <img src="assets/logo-banner.svg" alt="AgentInk" width="760">
</p>

# AgentInk

透過藍牙將 Codex 和 Antigravity 的用量傳送到 4.2 吋 InkFrame C3 或 C4 電子紙螢幕。

## [AgentInk v1.0.0](https://github.com/roviken/AgentInk/releases/tag/v1.0.0)

- **Windows x64**　完整解壓縮 Windows 壓縮檔，執行 `agentink.exe`。
- **macOS**　下載並解壓縮 macOS 原始碼，在裝有 Xcode 和 Flutter 3.50.3 的 Mac 上執行 `bash clients/flutter/build_macos.sh`。
- **ESP32-C3**　依照 [InkFrame 接線與韌體指南](firmware/inkframe/README.md) 確認螢幕驅動和 Flash 容量。

登入 CLI、設定更新間隔與連接藍牙的步驟請參閱[桌面用戶端說明](clients/flutter/README.md)。
