<p align="center">
  <img src="assets/logo.png" width="88" alt="">
</p>

<h1 align="center">AgentInk</h1>

<p align="center">
  <a href="README.md">English</a> · <a href="README.zh-CN.md">简体中文</a> · <a href="README.zh-TW.md">繁體中文</a>
</p>

AgentInk 將 **Codex 和 Antigravity 的剩餘額度**顯示在 4.2 吋電子紙螢幕上。桌面程式透過本機命令列工具讀取用量，產生 400 × 300 像素的畫面，再透過低功耗藍牙（BLE）傳送至 InkFrame 裝置。

[版本說明][release] · [下載 Windows x64 版][windows] · [macOS 原始碼][macos] · [InkFrame 韌體原始碼][firmware]

![AgentInk 桌面程式顯示額度預覽、附近的電子紙螢幕與更新設定](docs/agentink-desktop.png)

*目前介面採用簡體中文。截圖使用範例數據與模擬裝置。*

## 如何查看額度

| 資料來源 | 螢幕顯示內容 |
| --- | --- |
| Codex | 目前模型、剩餘上下文容量、5 小時和每週剩餘額度 |
| Antigravity | Gemini 與 Claude/GPT 兩組模型各自的 5 小時和每週剩餘額度 |

百分比代表**剩餘量**。剩餘量在 20% 以下（含）時，讀數會顯示為紅色。橫線代表暫時沒有資料。啟動更新期間或查詢失敗時，螢幕上的 **Cached** 標記代表 Antigravity 顯示的是上次儲存的讀數。

## 下載與安裝

| v1.0.0 下載 | 使用說明 |
| --- | --- |
| [Windows x64 免安裝版][windows] | 完整解壓縮後執行 `agentink.exe`，請保留同一資料夾內的其他檔案。 |
| [macOS 原始碼][macos] | 專案以 macOS 12 以上版本為目標。安裝 Xcode 與 Flutter 3.50.3 後，在解壓縮目錄執行 `bash clients/flutter/build_macos.sh`。 |
| [ESP32-C3 韌體原始碼][firmware] | 先依照[韌體指南](firmware/inkframe/README.md)確認螢幕驅動晶片和 Flash 容量，再使用 ESP-IDF 5.5.3 建置。 |

三個壓縮檔均提供 [SHA-256 校驗值][checksums]。Windows 版建置與自動化測試已通過。macOS 建置及實體螢幕的藍牙傳輸仍待驗證。

## 硬體相容性

兩種面板都使用 **ESP32-C3** 主控。InkFrame 型號中的 C3 與 C4 用來區分面板，選擇韌體前請核對螢幕或轉接板上的驅動晶片型號。

| 面板 | 驅動晶片 | 支援顏色 | 接線 |
| --- | --- | --- | --- |
| InkFrame C3 | SSD1683 | 黑、白、紅 | [C3 接線圖][c3] |
| InkFrame C4 | JD79668 | 黑、白、黃、紅 | [C4 接線圖][c4] |

目前的用量畫面在兩種面板上均使用黑、白、紅三色。AgentInk v1.0.0 僅支援 InkFrame BLE 協定，與舊版 EInkMonitor 韌體不相容。

## 首次連線

1. **登入命令列工具**。使用執行 AgentInk 的系統帳號登入 Codex 和 Antigravity CLI。建議使用 `agy` 1.5.22 或更新版本，執行 `agy usage --json` 確認能讀取額度。
2. **檢查畫面**。開啟 AgentInk，按一下「刷新用量」，確認預覽中的讀數。
3. **連接電子紙螢幕**。接通螢幕電源，開啟電腦藍牙，按一下「扫描设备」。若系統提示，請允許藍牙存取。核對裝置編號後按一下「连接」。
4. **傳送畫面**。按一下「发送画面」，等待裝置確認更新完成。

### 更新間隔與自動傳送

「刷新间隔」預設為 5 分鐘，可選擇 30 秒至 60 分鐘的預設間隔或「仅手动」。程式會儲存設定。無論選擇哪種模式，啟動時都會讀取一次用量。

「自动发送」預設關閉。啟用後，只有兩項用量均更新成功時才會自動傳送。切換 CLI 帳號後，請先更新再手動傳送，以免顯示上一個帳號的快取資料。

## 開發與測試

[Flutter 桌面程式](clients/flutter)在 Windows 和 macOS 上共用介面、畫面繪製與藍牙傳輸程式碼。Windows 透過 .NET 輔助程式讀取 Codex 資料，macOS 直接呼叫 Codex CLI 並讀取工作階段日誌。兩個平台均使用官方 Antigravity CLI。

安裝 Flutter 3.50.3 後，在儲存庫根目錄執行以下命令。

```sh
cd clients/flutter
flutter pub get
flutter analyze
flutter test
```

更多細節請參閱[桌面程式建置指南](clients/flutter/README.md)和 [InkFrame 通訊協定](firmware/inkframe/docs/protocol/README.md)。

## 授權條款

AgentInk 採用 [MIT 授權條款](LICENSE)。隨專案散布的 [InkFrame](https://github.com/roviken/InkFrame) 元件保留其[原始 MIT 授權條款](firmware/inkframe/LICENSE)。

[release]: https://github.com/roviken/AgentInk/releases/tag/v1.0.0
[windows]: https://github.com/roviken/AgentInk/releases/download/v1.0.0/AgentInk-Flutter-1.0.0-Windows-x64.zip
[macos]: https://github.com/roviken/AgentInk/releases/download/v1.0.0/AgentInk-Flutter-1.0.0-macOS-source.zip
[firmware]: https://github.com/roviken/AgentInk/releases/download/v1.0.0/AgentInk-Flutter-1.0.0-InkFrame-source.zip
[checksums]: https://github.com/roviken/AgentInk/releases/download/v1.0.0/SHA256SUMS.txt
[c3]: firmware/inkframe/docs/wiring-c3.svg
[c4]: firmware/inkframe/docs/wiring-c4.svg
