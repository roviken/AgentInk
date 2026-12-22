import 'dart:typed_data';

import 'package:agentink/display.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('quota conversion', () {
    expect(remaining({'weekly_used': 22}, 'weekly'), 78);
    expect(remaining({'weekly_rem': 0}, 'weekly'), 0);
    expect(remaining({}, 'weekly'), isNull);
  });
  test('black then red, MSB first', () {
    final pixels = Uint8List(480000)..fillRange(0, 480000, 255);
    pixels[0] = pixels[1] = 0;
    pixels[8 * 4 + 1] = 41;
    pixels[479997] = 0;
    final frame = pack(pixels);
    expect(frame.length, 30000);
    expect(frame[0], 128);
    expect(frame[15001], 128);
    expect(frame.last, 1);
    expect(frame.where((v) => v != 0).length, 3);
    expect(() => pack(Uint8List(1)), throwsArgumentError);
  });
  testWidgets('preview paints missing and low quotas', (tester) async {
    await tester.pumpWidget(
      CustomPaint(
        painter: Display({'weekly_used': 91}, {'gemini_5h': 50}, '12:00'),
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
