import 'dart:typed_data';

import 'package:agentink/inkframe.dart';
import 'package:ble_protocol/ble_protocol.dart';
import 'package:flutter_test/flutter_test.dart';

class SmallMtu extends SimulatedImageTransport {
  @override
  Future<void> sendData(Uint8List frameBytes) {
    expect(frameBytes.length, lessThanOrEqualTo(182));
    return super.sendData(frameBytes);
  }
}

void main() {
  test('185 byte MTU fits ATT writes and completes image', () async {
    final sim = SmallMtu();
    final data = Uint8List(30000)..last = 42;
    await BleImageTransport(sim)
        .sendFrame(encodedBytes: data, maxChunkBytes: 167);
    expect(sim.writtenBytes, data);
  });
  for (final c3 in [true, false]) {
    test(
      'InkFrame ${c3 ? "C3" : "C4"} pixel order and BLE round trip',
      () async {
        final planes = Uint8List(30000)
          ..[0] = 128
          ..[15000] = 32;
        final data = panelBytes(planes, c3: c3);
        expect(data.length, 30000);
        expect(data.first, c3 ? 127 : 0x1d);
        expect(data[15000], c3 ? 32 : 0x55);
        final sim = SimulatedImageTransport();
        await BleImageTransport(
          sim,
        ).sendFrame(encodedBytes: data, bwrPlanes: c3, width: 400, height: 300);
        expect(sim.writtenBytes, data);
      },
    );
  }
}
