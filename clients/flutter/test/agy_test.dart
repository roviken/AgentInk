import 'dart:convert';
import 'dart:io';

import 'package:agentink/agy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('select non-interactive quota command by version', () {
    expect(usageArgs('agy 1.5.22'), ['usage', '--json']);
    expect(usageArgs('1.6.2'), ['usage', '--json']);
    expect(usageArgs('1.5.21'), contains('/usage'));
    expect(() => usageArgs('1.1.10'), throwsFormatException);
    expect(() => usageArgs('unknown'), throwsFormatException);
  });
  test('parse grouped quota and preserve exhausted windows', () {
    Map group(String name, String window, num fraction) => {
      'name': name,
      'buckets': [
        {'window': window, 'remaining_fraction': fraction},
      ],
    };
    final raw = jsonEncode({
      'status': 'SUCCESS',
      'command': {
        'name': 'usage',
        'data': {
          'groups': [
            group('Gemini', '5h', .812),
            group('GPT', 'weekly', .43),
            group('Claude', 'weekly', 0),
            group('Gemini', 'weekly', 2),
          ],
        },
      },
    });
    expect(parseQuota(raw), {'gemini_5h': 81.2, 'claude_weekly': 0});
    expect(() => parseQuota('{}'), throwsFormatException);
  });
  test(
    'cache survives restart, replaces old values, ignores corruption',
    () async {
      final dir = await Directory.systemTemp.createTemp('agentink-test-');
      addTearDown(() => dir.delete(recursive: true));
      final f = File('${dir.path}/cache.json');
      final cache = QuotaCache(f);
      expect(await cache.read(), isNull);
      final now = DateTime.now();
      await cache.save((at: now, values: {'gemini_5h': 87}));
      await cache.save((at: now, values: {'gemini_5h': 0}));
      final restored = await QuotaCache(f).read();
      expect(restored?.values, {'gemini_5h': 0});
      expect(restored?.at, now);
      await f.writeAsString('{broken');
      expect(await cache.read(), isNull);
    },
  );
}
