import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:ble_protocol/ble_protocol.dart';
import 'package:universal_ble/universal_ble.dart';

import 'canlay_transport.dart';
import 'real_ble_image_transport.dart';

final _name = RegExp(r'^InkFrame-(C3|C4)-[0-9a-fA-F]{8}$');
final _canlayName = RegExp(r'(epd|canlay|eink|nrf|ble_?epd)', caseSensitive: false);

bool isSupportedDisplayDevice(BleDevice d) {
  final n = (d.name ?? d.rawName ?? '').trim();
  if (_name.hasMatch(n)) return true;
  if (d.services.any(isCanlayServiceUuid)) return true;
  return n.isNotEmpty && _canlayName.hasMatch(n);
}

// AgentInk uses set bits for both pigments. SSD1683 inverts black,
// JD79668 packs four pixels per byte (black=0, white=1, red=3).
Uint8List panelBytes(Uint8List planes, {required bool c3}) {
  if (planes.length != 30000) {
    throw ArgumentError('Expected two 400 × 300 planes');
  }
  if (c3) {
    final out = Uint8List.fromList(planes);
    for (var i = 0; i < 15000; i++) {
      out[i] ^= 255;
    }
    return out;
  }
  final out = Uint8List(30000);
  for (var i = 0; i < 120000; i++) {
    final mask = 128 >> (i % 8);
    final code = planes[15000 + i ~/ 8] & mask != 0
        ? 3
        : planes[i ~/ 8] & mask != 0
        ? 0
        : 1;
    out[i ~/ 4] |= code << (6 - 2 * (i % 4));
  }
  return out;
}

typedef ScreenDevice = ({String id, String name, int? rssi});

class InkFrame {
  RealBleImageTransport? transport;
  CanlaySession? canlay;
  bool canlayFourColor = false;
  StreamSubscription<bool>? link;
  String name = '';
  Future<void> scan(void Function(ScreenDevice) found) async {
    if (Platform.isMacOS) {
      final state = await UniversalBle.getBluetoothAvailabilityState();
      if (state == AvailabilityState.unauthorized) {
        throw StateError('请在系统设置的「隐私与安全性 → 蓝牙」中允许 AgentInk');
      }
      if (state == AvailabilityState.poweredOff) {
        throw StateError('请先打开 Mac 蓝牙');
      }
    }
    final sub = UniversalBle.scanStream.listen((d) {
      if (isSupportedDisplayDevice(d)) {
        final raw = (d.name ?? d.rawName ?? '').trim();
        final label = raw.isNotEmpty ? raw : 'Canlay EPD (${d.deviceId})';
        found((id: d.deviceId, name: label, rssi: d.rssi));
      }
    });
    try {
      await UniversalBle.startScan();
      try {
        await Future<void>.delayed(const Duration(seconds: 5));
      } finally {
        await UniversalBle.stopScan();
      }
    } finally {
      await sub.cancel();
    }
  }

  Future<void> connect(String id, String model, void Function() lost) async {
    await UniversalBle.connect(id);
    name = model;
    if (_name.hasMatch(model)) {
      final channel = RealBleImageTransport(id);
      transport = channel;
      link = UniversalBle.connectionStream(id).listen((up) {
        if (!up && transport == channel) {
          unawaited(close(disconnect: false));
          lost();
        }
      });
      try {
        await channel.prepare();
        if (transport != channel) throw StateError('蓝牙连接已断开');
      } catch (_) {
        await close();
        rethrow;
      }
      return;
    }

    final session = CanlaySession(id);
    canlay = session;
    link = UniversalBle.connectionStream(id).listen((up) {
      if (!up && canlay == session) {
        unawaited(close(disconnect: false));
        lost();
      }
    });
    try {
      await session.prepare();
      if (canlay != session) throw StateError('蓝牙连接已断开');
    } catch (_) {
      await close();
      rethrow;
    }
  }

  Future<void> close({bool disconnect = true}) async {
    final channel = transport;
    final session = canlay;
    transport = null;
    canlay = null;
    final subscription = link;
    link = null;
    await subscription?.cancel();
    await channel?.dispose();
    await session?.dispose();
    final activeId = channel?.deviceId ?? session?.deviceId;
    if (disconnect && activeId != null) {
      await UniversalBle.disconnect(activeId);
    }
  }

  Future<String> send(Uint8List planes, void Function(String) progress) async {
    final session = canlay;
    if (session != null) {
      await session.sendPlanes(planes, progress, fourColor: canlayFourColor);
      return '墨水屏已确认刷新';
    }
    final channel = transport;
    if (channel == null) throw StateError('请重新连接墨水屏');
    final c3 = name.startsWith('InkFrame-C3-');
    await BleImageTransport(channel).sendFrame(
      encodedBytes: panelBytes(planes, c3: c3),
      maxChunkBytes: channel.maxChunkBytes,
      bwrPlanes: c3,
      width: 400,
      height: 300,
      onProgress: (n, total) => progress('正在传输  ${(n * 100 / total).round()}%'),
      onRefreshing: () => progress('墨水屏正在刷新…'),
    );
    return '墨水屏已确认刷新';
  }
}
