[English](README.md) · [简体中文](README.zh-CN.md) · [繁體中文](README.zh-TW.md)

<p align="center">
  <img src="assets/logo-banner.svg" alt="AgentInk" width="760">
</p>

# AgentInk

通过蓝牙将 Codex 和 Antigravity 的用量发送到 4.2 英寸 InkFrame C3 或 C4 墨水屏。

## [AgentInk v1.0.0](https://github.com/roviken/AgentInk/releases/tag/v1.0.0)

- **Windows x64**　完整解压 Windows 压缩包，运行 `agentink.exe`。
- **macOS**　下载并解压 macOS 源码包，在装有 Xcode 和 Flutter 3.50.3 的 Mac 上运行 `bash clients/flutter/build_macos.sh`。
- **ESP32-C3**　按 [InkFrame 接线和固件指南](firmware/inkframe/README.md) 核对屏幕驱动和 Flash 容量。

登录 CLI、设置刷新间隔和连接蓝牙的步骤见[桌面客户端说明](clients/flutter/README.md)。
