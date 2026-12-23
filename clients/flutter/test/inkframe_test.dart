import 'dart:typed_data';

import 'package:agentink/canlay_transport.dart';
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
  test('Canlay907 CRC16, Web block packet, APP info, and bitmap', () {
    final payload = Uint8List.fromList([1, 2, 3, 4]);
    final crc = canlayCrc16(payload);
    final block0 = canlayWebBlockPacket(
      blockId: 0,
      totalBlocks: 10,
      layer: 0x0F,
      payload: payload,
    );
    expect(block0[0], 0x31);
    expect(block0[5], 0x0F);
    expect(block0[10], crc & 0xFF);
    expect(block0[11], (crc >> 8) & 0xFF);

    final block1 = canlayWebBlockPacket(
      blockId: 1,
      totalBlocks: 10,
      layer: 0x00,
      payload: payload,
    );
    expect(block1[5], 0xF0);

    final info = canlayAppPicInfoPacket(30000);
    expect(info, [0x01, 0x00, 0x30, 0x75, 0x00, 0x00]);

    expect(canlayMissingBlocks(Uint8List.fromList([0x05]), 4), [1, 3]);

    final planes = Uint8List(30000)
      ..[0] = 128
      ..[15000] = 32;
    final four = packCanlayFourColor(planes);
    expect(four.length, 30000);
    expect(four.first, 0x1d);
    expect(four[15000], 0x55);
  });
}
