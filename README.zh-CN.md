<p align="center">
  <img src="assets/logo.png" width="88" alt="">
</p>

<h1 align="center">AgentInk</h1>

<p align="center">
  <a href="README.md">English</a> · <a href="README.zh-CN.md">简体中文</a> · <a href="README.zh-TW.md">繁體中文</a>
</p>

AgentInk 将 **Codex 和 Antigravity 的剩余额度**显示在 4.2 英寸墨水屏上。桌面客户端通过本机命令行工具读取用量，生成 400 × 300 像素的画面，再通过低功耗蓝牙（BLE）发送到 InkFrame 设备。

[发布说明][release] · [Windows x64 下载][windows] · [macOS 源码][macos] · [InkFrame 固件源码][firmware]

![AgentInk 桌面客户端显示额度预览、附近的墨水屏和刷新设置](docs/agentink-desktop.png)

*截图使用示例额度和模拟设备。*

## 如何查看额度

| 数据来源 | 屏幕显示内容 |
| --- | --- |
| Codex | 当前模型、剩余上下文、5 小时和每周剩余额度 |
| Antigravity | Gemini 与 Claude/GPT 两组模型各自的 5 小时和每周剩余额度 |

百分比表示**剩余量**。剩余量不超过 20% 时，读数显示为红色。横线表示暂时没有数据。启动刷新期间或查询失败时，屏幕上的 **Cached** 标记表示 Antigravity 显示的是上次保存的读数。

## 下载安装

| v1.0.0 下载 | 使用说明 |
| --- | --- |
| [Windows x64 便携版][windows] | 完整解压后运行 `agentink.exe`，请保留同目录下的配套文件。 |
| [macOS 源码][macos] | 工程目标为 macOS 12 及以上。安装 Xcode 和 Flutter 3.50.3 后，在解压目录执行 `bash clients/flutter/build_macos.sh`。 |
| [ESP32-C3 固件源码][firmware] | 先按[固件指南](firmware/inkframe/README.md)确认屏幕驱动和 Flash 容量，再使用 ESP-IDF 5.5.3 构建。 |

三个压缩包均提供 [SHA-256 校验值][checksums]。Windows 发布版构建和自动化测试已通过。macOS 构建及蓝牙实屏传图尚未完成验证。

## 硬件兼容性

两种面板都使用 **ESP32-C3** 主控。InkFrame 型号中的 C3 和 C4 用于区分面板，选择固件前请核对屏幕或转接板上的驱动型号。

| 面板 | 驱动芯片 | 支持颜色 | 接线 |
| --- | --- | --- | --- |
| InkFrame C3 | SSD1683 | 黑、白、红 | [C3 接线图][c3] |
| InkFrame C4 | JD79668 | 黑、白、黄、红 | [C4 接线图][c4] |

当前用量画面在两种面板上均使用黑、白、红三色。AgentInk v1.0.0 仅支持 InkFrame BLE 协议，与旧版 EInkMonitor 固件不兼容。

## 首次连接

1. **登录命令行工具**。使用运行 AgentInk 的系统账号登录 Codex 和 Antigravity CLI。建议使用 `agy` 1.5.22 或更高版本，运行 `agy usage --json` 确认可以读取额度。
2. **检查画面**。打开 AgentInk，点击「刷新用量」，确认预览中的读数。
3. **连接墨水屏**。给墨水屏通电，打开电脑蓝牙，点击「扫描设备」。如系统提示，请允许蓝牙访问。核对设备编号后点击「连接」。
4. **发送画面**。点击「发送画面」，等待设备确认刷新完成。

### 刷新间隔与自动发送

「刷新间隔」默认为 5 分钟，可选择 30 秒至 60 分钟的预设间隔或「仅手动」。客户端会保存设置。无论选择哪种模式，启动时都会读取一次用量。

「自动发送」默认关闭。开启后，只有两项用量均刷新成功时才会自动发送。切换 CLI 账号后，请先刷新再手动发送，以免显示上一个账号的缓存数据。

## 开发与测试

[Flutter 客户端](clients/flutter)在 Windows 和 macOS 上共用界面、画面渲染和蓝牙传输代码。Windows 通过 .NET 辅助程序读取 Codex 数据，macOS 直接调用 Codex CLI 并读取会话日志。两个平台均使用官方 Antigravity CLI。

安装 Flutter 3.50.3 后，在仓库根目录执行以下命令。

```sh
cd clients/flutter
flutter pub get
flutter analyze
flutter test
```

更多细节见[桌面客户端构建指南](clients/flutter/README.md)和 [InkFrame 通信协议](firmware/inkframe/docs/protocol/README.md)。

## 许可证

AgentInk 采用 [MIT 许可证](LICENSE)。随项目分发的 [InkFrame](https://github.com/roviken/InkFrame) 组件保留其[原始 MIT 许可证](firmware/inkframe/LICENSE)。

[release]: https://github.com/roviken/AgentInk/releases/tag/v1.0.0
[windows]: https://github.com/roviken/AgentInk/releases/download/v1.0.0/AgentInk-Flutter-1.0.0-Windows-x64.zip
[macos]: https://github.com/roviken/AgentInk/releases/download/v1.0.0/AgentInk-Flutter-1.0.0-macOS-source.zip
[firmware]: https://github.com/roviken/AgentInk/releases/download/v1.0.0/AgentInk-Flutter-1.0.0-InkFrame-source.zip
[checksums]: https://github.com/roviken/AgentInk/releases/download/v1.0.0/SHA256SUMS.txt
[c3]: firmware/inkframe/docs/wiring-c3.svg
[c4]: firmware/inkframe/docs/wiring-c4.svg
