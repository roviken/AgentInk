import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:universal_ble/universal_ble.dart';

const canlayWebServiceUuid = '62750001-d828-918d-fb46-b6c11c675aec';
const canlayWebWriteUuid = '62750002-d828-918d-fb46-b6c11c675aec';
const canlayWebNotifyUuid = '62750003-d828-918d-fb46-b6c11c675aec';

const canlayAppServiceUuid = '0000ff01-0000-1000-8000-00805f9b34fb';
const canlayAppDataUuid = '0000ff02-0000-1000-8000-00805f9b34fb';
const canlayAppCmdUuid = '0000ff03-0000-1000-8000-00805f9b34fb';
const canlayAppNotifyUuid = '0000ff04-0000-1000-8000-00805f9b34fb';

bool isCanlayServiceUuid(String uuid) {
  final u = uuid.toLowerCase();
  return u == canlayWebServiceUuid ||
      u == canlayAppServiceUuid ||
      u == 'ff01' ||
      u == '6275';
}

/// CRC16-CCITT (LSB-first, poly 0x8408) matching Canlay907/js/ble_transfer.js.
int canlayCrc16(Uint8List data) {
  var crc = 0xFFFF;
  for (var i = 0; i < data.length; i++) {
    crc ^= data[i];
    for (var j = 0; j < 8; j++) {
      crc = (crc & 1) != 0 ? ((crc >> 1) ^ 0x8408) : (crc >> 1);
    }
  }
  return crc & 0xFFFF;
}

/// Builds a WRITE_BLOCK (0x31) packet for Canlay907 Web BLE protocol.
Uint8List canlayWebBlockPacket({
  required int blockId,
  required int totalBlocks,
  required int layer,
  required Uint8List payload,
}) {
  final crc = canlayCrc16(payload);
  final cfg = (blockId == 0 ? 0x00 : 0xF0) | (layer & 0x0F);
  final packet = Uint8List(8 + payload.length);
  packet[0] = 0x31; // EpdCmd.WRITE_BLOCK
  packet[1] = blockId & 0xFF;
  packet[2] = (blockId >> 8) & 0xFF;
  packet[3] = totalBlocks & 0xFF;
  packet[4] = (totalBlocks >> 8) & 0xFF;
  packet[5] = cfg;
  packet.setRange(6, 6 + payload.length, payload);
  packet[6 + payload.length] = crc & 0xFF;
  packet[7 + payload.length] = (crc >> 8) & 0xFF;
  return packet;
}

/// Builds a SEND_PIC_INFO (0x01) packet for Canlay907 APP BLE protocol.
Uint8List canlayAppPicInfoPacket(int totalBytes, {int compressType = 0}) {
  return Uint8List.fromList([
    0x01,
    compressType & 0xFF,
    totalBytes & 0xFF,
    (totalBytes >> 8) & 0xFF,
    (totalBytes >> 16) & 0xFF,
    (totalBytes >> 24) & 0xFF,
  ]);
}

/// Parses the 0xA1 status bitmap to return missing block indices.
List<int> canlayMissingBlocks(Uint8List? bitmap, int totalBlocks) {
  final missing = <int>[];
  if (bitmap == null || bitmap.isEmpty) {
    for (var i = 0; i < totalBlocks; i++) {
      missing.add(i);
    }
    return missing;
  }
  for (var i = 0; i < totalBlocks; i++) {
    final byteIdx = i >> 3;
    final bitIdx = i & 7;
    if (byteIdx >= bitmap.length || (bitmap[byteIdx] & (1 << bitIdx)) == 0) {
      missing.add(i);
    }
  }
  return missing;
}

/// Packs two 400x300 1-bit B/R planes into 2-bit-per-pixel 4-color data
/// (black=0, white=1, red=3) matching Canlay907 packE5_2bit.
Uint8List packCanlayFourColor(Uint8List planes) {
  if (planes.length != 30000) {
    throw ArgumentError('Expected 30000 bytes (two 400 x 300 planes)');
  }
  final out = Uint8List(30000);
  for (var i = 0; i < 120000; i++) {
    final mask = 128 >> (i % 8);
    final code = (planes[15000 + (i >> 3)] & mask) != 0
        ? 3
        : (planes[i >> 3] & mask) != 0
        ? 0
        : 1;
    out[i >> 2] |= code << (6 - 2 * (i % 4));
  }
  return out;
}

enum CanlayMode { web, app }

class CanlaySession {
  CanlaySession(this.deviceId);

  final String deviceId;
  CanlayMode? mode;
  int _mtu = 23;
  StreamSubscription<Uint8List>? _notifySub;
  Completer<Uint8List?>? _statusWaiter;

  Future<void> prepare() async {
    final services = await UniversalBle.discoverServices(deviceId);
    String? webService;
    String? appService;
    var hasWebNotify = false;
    var hasAppNotify = false;

    for (final s in services) {
      final su = s.uuid.toLowerCase();
      if (su == canlayWebServiceUuid) {
        webService = s.uuid;
        for (final c in s.characteristics) {
          if (c.uuid.toLowerCase() == canlayWebNotifyUuid) hasWebNotify = true;
        }
      } else if (su == canlayAppServiceUuid || su == 'ff01') {
        appService = s.uuid;
        for (final c in s.characteristics) {
          if (c.uuid.toLowerCase() == canlayAppNotifyUuid ||
              c.uuid.toLowerCase() == 'ff04') {
            hasAppNotify = true;
          }
        }
      }
    }

    if (webService != null) {
      mode = CanlayMode.web;
      if (hasWebNotify) {
        await UniversalBle.subscribeNotifications(
          deviceId,
          canlayWebServiceUuid,
          canlayWebNotifyUuid,
        );
      }
    } else if (appService != null) {
      mode = CanlayMode.app;
      if (hasAppNotify) {
        await UniversalBle.subscribeNotifications(
          deviceId,
          canlayAppServiceUuid,
          canlayAppNotifyUuid,
        );
      }
    } else {
      throw StateError('设备不包含 Canlay907 兼容的墨水屏服务（62750001 / 0000ff01）');
    }

    _notifySub = UniversalBle.characteristicValueStream(
      deviceId,
      mode == CanlayMode.web ? canlayWebNotifyUuid : canlayAppNotifyUuid,
    ).listen(_onNotify);

    try {
      _mtu = await UniversalBle.requestMtu(deviceId, 247);
    } catch (_) {
      _mtu = 23;
    }
  }

  void _onNotify(Uint8List data) {
    if (data.isNotEmpty && data[0] == 0xA1 && _statusWaiter != null) {
      final waiter = _statusWaiter!;
      _statusWaiter = null;
      waiter.complete(data.length > 7 ? data.sublist(7) : Uint8List(0));
    }
  }

  Future<void> dispose() async {
    _statusWaiter?.complete(null);
    _statusWaiter = null;
    await _notifySub?.cancel();
    _notifySub = null;
  }

  Future<void> sendPlanes(
    Uint8List planes,
    void Function(String) progress, {
    bool fourColor = false,
  }) async {
    if (planes.length != 30000) {
      throw ArgumentError('Expected 30000 bytes (two 400 x 300 planes)');
    }
    if (fourColor) {
      final packed = packCanlayFourColor(planes);
      if (mode == CanlayMode.web) {
        await _writeWeb(Uint8List.fromList([0x01]), withResponse: true);
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await _sendWebLayer(packed, 0x00, '四色图像', progress);
        progress('墨水屏正在刷新…');
        await _writeWeb(Uint8List.fromList([0x05]), withResponse: true);
      } else if (mode == CanlayMode.app) {
        await _sendApp(packed, progress, epdType: 0x04);
      } else {
        throw StateError('墨水屏尚未完成初始化');
      }
      return;
    }

    // Invert black plane so 0=black, 1=white (matching SSD1683 / Canlay907).
    final bw = Uint8List(15000);
    for (var i = 0; i < 15000; i++) {
      bw[i] = planes[i] ^ 0xFF;
    }
    final red = Uint8List.sublistView(planes, 15000, 30000);

    if (mode == CanlayMode.web) {
      await _sendWeb(bw, red, progress);
    } else if (mode == CanlayMode.app) {
      final combined = Uint8List(30000)
        ..setRange(0, 15000, bw)
        ..setRange(15000, 30000, red);
      await _sendApp(combined, progress, epdType: 0x06);
    } else {
      throw StateError('墨水屏尚未完成初始化');
    }
  }

  Future<void> _writeWeb(Uint8List bytes, {bool withResponse = true}) {
    return UniversalBle.write(
      deviceId,
      canlayWebServiceUuid,
      canlayWebWriteUuid,
      bytes,
      withoutResponse: !withResponse,
    );
  }

  Future<Uint8List?> _queryWebStatus() async {
    final waiter = Completer<Uint8List?>();
    _statusWaiter = waiter;
    try {
      await _writeWeb(Uint8List.fromList([0x32]), withResponse: true);
    } catch (_) {
      if (_statusWaiter == waiter) _statusWaiter = null;
      return null;
    }
    return waiter.future.timeout(
      const Duration(seconds: 2),
      onTimeout: () {
        if (_statusWaiter == waiter) _statusWaiter = null;
        return null;
      },
    );
  }

  Future<void> _sendWebLayer(
    Uint8List data,
    int layer,
    String label,
    void Function(String) progress,
  ) async {
    final chunkSize = max(_mtu - 8, 20);
    final totalBlocks = (data.length + chunkSize - 1) ~/ chunkSize;
    final sessionId = DateTime.now().millisecondsSinceEpoch & 0xFF;
    await _writeWeb(Uint8List.fromList([0x33, sessionId]), withResponse: true);
    await Future<void>.delayed(const Duration(milliseconds: 100));

    for (var round = 0; round < 3; round++) {
      List<int> missing;
      if (round == 0) {
        missing = List<int>.generate(totalBlocks, (i) => i);
      } else {
        final bitmap = await _queryWebStatus();
        missing = canlayMissingBlocks(bitmap, totalBlocks);
        if (missing.isEmpty) return;
      }

      for (var i = 0; i < missing.length; i++) {
        final blockId = missing[i];
        final start = blockId * chunkSize;
        final end = min(start + chunkSize, data.length);
        final payload = Uint8List.sublistView(data, start, end);
        final useResponse = ((i + 1) % 20 == 0) || (i == missing.length - 1);
        final packet = canlayWebBlockPacket(
          blockId: blockId,
          totalBlocks: totalBlocks,
          layer: layer,
          payload: payload,
        );
        await _writeWeb(packet, withResponse: useResponse);
        final pct = ((i + 1) * 100 / missing.length).round();
        progress('正在传输$label  $pct%');
      }

      await Future<void>.delayed(const Duration(milliseconds: 150));
      if (round == 0) {
        final bitmap = await _queryWebStatus();
        if (bitmap != null && canlayMissingBlocks(bitmap, totalBlocks).isEmpty) {
          return;
        }
        if (bitmap == null) {
          // Device has no 0xA1 ack notification; assume single pass succeeded.
          return;
        }
      }
    }
    throw StateError('Canlay907 Web 传输重试失败');
  }

  Future<void> _sendWeb(
    Uint8List bw,
    Uint8List red,
    void Function(String) progress,
  ) async {
    await _writeWeb(Uint8List.fromList([0x01]), withResponse: true);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await _sendWebLayer(bw, 0x0F, '黑白图层', progress);
    await _sendWebLayer(red, 0x00, '红色图层', progress);
    progress('墨水屏正在刷新…');
    await _writeWeb(Uint8List.fromList([0x05]), withResponse: true);
  }

  Future<void> _sendApp(
    Uint8List data,
    void Function(String) progress, {
    int epdType = 0x06,
  }) async {
    const epdIndex = 1;
    await UniversalBle.write(
      deviceId,
      canlayAppServiceUuid,
      canlayAppCmdUuid,
      Uint8List.fromList([0x00, epdType, epdIndex]),
      withoutResponse: false,
    );
    await Future<void>.delayed(const Duration(milliseconds: 100));

    await UniversalBle.write(
      deviceId,
      canlayAppServiceUuid,
      canlayAppCmdUuid,
      canlayAppPicInfoPacket(data.length),
      withoutResponse: false,
    );
    await Future<void>.delayed(const Duration(milliseconds: 200));

    final packetSize = max(20, _mtu - 3);
    var pos = 0;
    var count = 0;
    while (pos < data.length) {
      final end = min(pos + packetSize, data.length);
      final chunk = Uint8List.sublistView(data, pos, end);
      await UniversalBle.write(
        deviceId,
        canlayAppServiceUuid,
        canlayAppDataUuid,
        chunk,
        withoutResponse: true,
      );
      pos = end;
      count++;
      progress('正在传输  ${(pos * 100 / data.length).round()}%');
      if (count % 39 == 0 && pos < data.length) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    }
    progress('墨水屏正在刷新…');
    await Future<void>.delayed(const Duration(milliseconds: 1000));
  }
}
