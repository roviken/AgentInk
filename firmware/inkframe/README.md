# InkFrame for AgentInk

本目录收录 [roviken/InkFrame](https://github.com/roviken/InkFrame/tree/2985fb77113be122fd56cc3f9beb58f1d1c46008) 的 ESP32-C3 固件、接线图、协议与 Dart 包。Flutter 客户端的 `lib/real_ble_image_transport.dart` 同样来自此版本。版权及许可见 [LICENSE](LICENSE)。

先确认主控为 ESP32-C3，再核对屏幕驱动和 Flash 容量。原 AgentInk 接线不能直接假定兼容。请看 [固件说明](firmware/esp32c3/README.md)、[C3 接线图](docs/wiring-c3.svg) 或 [C4 接线图](docs/wiring-c4.svg)。上游 SSD1683 仍待实屏验收。不要刷到 ESP32-S3。

在 ESP-IDF 5.5.3 环境进入 `firmware/esp32c3`，按实际硬件只执行对应的一条命令。8 MB 板将 4mb 改为 8mb。

```sh
# SSD1683 三色
python scripts/build.py --flash 4mb --panel C3
# JD79668 四色
python scripts/build.py --flash 4mb --panel C4
```

先备份原固件，再按上游说明使用同一构建目录的 flash_args 和全部配套文件。Flutter 客户端只接入 BLE 画面传输。未集成 OTA 刷写。C4 使用四色编码，当前用量画面仅用黑白红。
