<p align="center">
  <img src="assets/logo.png" width="88" alt="">
</p>

<h1 align="center">AgentInk</h1>

<p align="center">
  <a href="README.md">English</a> · <a href="README.zh-CN.md">简体中文</a> · <a href="README.zh-TW.md">繁體中文</a>
</p>

AgentInk displays your remaining **Codex and Antigravity quotas** on a 4.2-inch e-paper screen. The desktop app reads usage from your local CLI sessions, renders a 400 × 300 image, and sends it to an InkFrame device over Bluetooth Low Energy (BLE).

[Release notes][release] · [Windows x64][windows] · [macOS source][macos] · [InkFrame firmware source][firmware]

![AgentInk desktop preview showing remaining quotas, nearby InkFrame displays, and refresh settings](docs/agentink-desktop.png)

*The desktop interface is in Simplified Chinese. The preview shows sample readings and simulated devices.*

## Reading the display

| Source | What the screen shows |
| --- | --- |
| Codex | Active model, remaining context, and remaining five-hour and weekly quotas |
| Antigravity | Separate five-hour and weekly quotas for Gemini and the Claude/GPT group |

Percentages show **how much remains**. A reading of 20% or less appears in red. A dash means the reading is unavailable. A **Cached** label identifies the last saved Antigravity reading while the app refreshes or when a query fails.

## Installation

| v1.0.0 download | Instructions |
| --- | --- |
| [Windows x64 · Portable ZIP][windows] | Extract the entire archive and run `agentink.exe`. Keep the companion files alongside the executable. |
| [macOS · Source code][macos] | On a Mac with Xcode and Flutter 3.50.3, extract the archive and run `bash clients/flutter/build_macos.sh` from its root. The project targets macOS 12 or later. |
| [ESP32-C3 · Firmware source][firmware] | Select the panel driver and flash capacity in the [firmware guide](firmware/inkframe/README.md) before building with ESP-IDF 5.5.3. |

[SHA-256 checksums][checksums] are available for all three archives. The Windows build and automated tests passed. The macOS build and image transfers to physical displays remain unverified.

## Display compatibility

Both panels use an **ESP32-C3** controller. C3 and C4 identify the panel type. Check the driver printed on the panel or adapter before choosing a firmware build.

| Panel | Driver | Supported colors | Wiring |
| --- | --- | --- | --- |
| InkFrame C3 | SSD1683 | Black, white, red | [C3 diagram][c3] |
| InkFrame C4 | JD79668 | Black, white, yellow, red | [C4 diagram][c4] |

The dashboard uses black, white, and red on both panels. AgentInk v1.0.0 requires the InkFrame BLE protocol. Legacy EInkMonitor firmware is incompatible.

## First connection

1. **Sign in locally.** Sign in to the Codex and Antigravity CLIs under the same operating system account that runs AgentInk. For Antigravity, use `agy` 1.5.22 or later and verify that `agy usage --json` returns quota data.
2. **Check the preview.** Launch AgentInk and select **刷新用量** (Refresh usage). Confirm the readings before sending a frame.
3. **Connect the display.** Power on the display, enable Bluetooth, and select **扫描设备** (Scan). Grant Bluetooth access if prompted. Match the device ID and select **连接** (Connect).
4. **Send the image.** Select **发送画面** (Send to display). Wait for the display to acknowledge the refresh.

### Refresh and automatic sending

**刷新间隔** (Refresh interval) defaults to five minutes. Choose an interval from 30 seconds to 60 minutes, or select **仅手动** (Manual only). The app remembers your choice and checks usage once at startup in every mode.

**自动发送** (Auto-send) is off by default. When enabled, AgentInk sends a frame only after both providers refresh successfully. If you switch CLI accounts, refresh before sending manually because cached readings may belong to your previous account.

## Development

The [Flutter client](clients/flutter) shares its interface, image renderer, and BLE transport across Windows and macOS. Windows uses a .NET helper for Codex. macOS queries the Codex CLI and reads session logs directly. Both platforms use the official Antigravity CLI.

From the repository root, run the following commands with Flutter 3.50.3 installed.

```sh
cd clients/flutter
flutter pub get
flutter analyze
flutter test
```

See the [desktop build guide](clients/flutter/README.md) and [InkFrame protocol](firmware/inkframe/docs/protocol/README.md) for platform and hardware details.

## License

AgentInk is licensed under the [MIT License](LICENSE). The bundled [InkFrame](https://github.com/roviken/InkFrame) components retain their [original MIT license](firmware/inkframe/LICENSE).

[release]: https://github.com/roviken/AgentInk/releases/tag/v1.0.0
[windows]: https://github.com/roviken/AgentInk/releases/download/v1.0.0/AgentInk-Flutter-1.0.0-Windows-x64.zip
[macos]: https://github.com/roviken/AgentInk/releases/download/v1.0.0/AgentInk-Flutter-1.0.0-macOS-source.zip
[firmware]: https://github.com/roviken/AgentInk/releases/download/v1.0.0/AgentInk-Flutter-1.0.0-InkFrame-source.zip
[checksums]: https://github.com/roviken/AgentInk/releases/download/v1.0.0/SHA256SUMS.txt
[c3]: firmware/inkframe/docs/wiring-c3.svg
[c4]: firmware/inkframe/docs/wiring-c4.svg
