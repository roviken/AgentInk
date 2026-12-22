# AgentInk Flutter 1.0.0（Windows x64 / macOS）

## macOS

工程的最低部署目标为 macOS 12。请在装好 Xcode 和 Flutter 3.50.3 的 Mac 上打开终端，进入源码包中的 `clients/flutter`，保留同级目录结构中的 `../../firmware/inkframe/packages`。

```bash
bash build_macos.sh
open build/macos/Build/Products/Release/AgentInk.app
```

脚本先检查代码和测试，编译后检查蓝牙声明、插件注册及本地签名，输出 `build/AgentInk-macOS.zip`。可通过仓库的 AgentInk macOS 工作流手动触发相同构建。此流程未配置 Developer ID 分发签名及 Apple 公证。首次扫描时允许蓝牙访问；若拒绝，请在系统设置的「隐私与安全性 → 蓝牙」中授权。

Mac 版使用本机 CLI 和会话文件，采用非 App Sandbox 的桌面应用配置，无需 Windows 辅助程序。先登录 Codex 和 Antigravity。启动时会查找 PATH、Homebrew、`~/.local/bin` 等常用目录。使用 nvm 等工具时，如从 Finder 找不到 CLI，可在已能执行 `codex` 和 `agy` 的终端中直接运行 `build/macos/Build/Products/Release/AgentInk.app/Contents/MacOS/AgentInk`。

Codex 通过 app-server 读取账户额度，并从 `CODEX_HOME`（默认 `~/.codex`）下的 sessions 读取最近的上下文和任务状态。实时查询失败时可使用会话中未过期的额度。Mac 的刷新间隔和额度缓存位于 `~/Library/Application Support/AgentInk/`。

## Windows

在安装 Flutter、Visual Studio C++ 桌面开发工具和 Windows SDK 的 Windows 电脑上，在本目录执行以下命令。

```powershell
flutter pub get
flutter analyze
flutter test
flutter run -d windows
flutter build windows --release
```

分发时复制整个 `build/windows/x64/runner/Release` 目录，启动 `agentink.exe`。CMake 会用 .NET Framework 编译 `AgentInkBridge.exe`，通过标准输入输出逐行交换命令和 JSON。编译时保留相邻的 `../windows` 源码目录。运行时无需 WebView2。

仅支持 InkFrame 蓝牙设备。打开墨水屏，点击「扫描设备」，按三色或四色型号和广播名末尾的设备编号选择「连接」。列表显示扫描时的信号强度，悬停可查看完整设备地址。发送前检查预览。红色表示剩余额度不超过 20%。在「刷新间隔」中选择 30 秒到 60 分钟或仅手动。默认 5 分钟，修改后立即重新计时并保存。仅手动模式下仍会在启动时读取一次。自动发送默认关闭，两项用量均成功读取后才会自动发送。读取失败时保留上次读数，手动发送可能包含旧数据。

此版本尚未移植托盘、自启动、手动 JSON 导入和代理设置。使用这些功能请保留原客户端。避免两个客户端同时连接同一设备。


## Antigravity 额度

两端均使用当前系统用户的官方 agy CLI 登录。建议使用 1.5.22 或更高版本并在终端确认 `agy usage --json` 能返回额度。1.1.11 到 1.5.21 使用 `/usage` 兼容模式。查询继承 CLI 的环境变量，AgentInk 无需 Google OAuth 配置。辅助程序仅处理 Codex。

首次启动需等待一次在线查询。此后先显示上次成功结果，按所选间隔后台刷新。Windows 仅将额度百分比和读取时间保存在 `%LOCALAPPDATA%\AgentInk\antigravity.json`。同一系统用户切换 CLI 账号时，首次刷新前的缓存可能来自前一个账号。关闭程序并删除该文件即可清除。失败时屏幕标记 Cached，客户端提示已过期，不自动发送该次结果。
