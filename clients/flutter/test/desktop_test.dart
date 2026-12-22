import 'dart:io';

import 'package:agentink/codex.dart';
import 'package:agentink/desktop_paths.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('macOS Finder path and Application Support', () {
    const env = {'HOME': '/Users/Ren', 'PATH': '/usr/bin:/bin:.'};
    expect(
      supportRoot(env, mac: true),
      '/Users/Ren/Library/Application Support',
    );
    final dirs = cliFolders(env, mac: true);
    expect(
      dirs,
      containsAll([
        '/Users/Ren/.local/bin',
        '/opt/homebrew/bin',
        '/usr/local/bin',
        '/Applications/Codex.app/Contents/Resources',
      ]),
    );
    expect(dirs, isNot(contains('.')));
    expect(supportRoot({'LOCALAPPDATA': 'win'}, mac: false), 'win');
  });
  test('Codex rate limit selection, windows and expiration', () {
    final now = DateTime.utc(2026);
    expect(
      codexRates({
        'rateLimitsByLimitId': {
          'codex': {
            'primary': {'usedPercent': 17, 'windowDurationMins': 10080},
            'secondary': {'usedPercent': 21, 'windowDurationMins': 300},
          },
        },
      }, now),
      {'weekly_used': 17, 'five_hour_used': 21},
    );
    expect(
      codexRates({
        'primary': {'used_percent': 85, 'resets_at': 10},
      }, now),
      isEmpty,
    );
    expect(
      codexRates({
        'limit_id': 'other',
        'primary': {'used_percent': 5},
      }, now),
      isEmpty,
    );
  });
  test('reads context, usage and task state from a session tail', () {
    final dir = Directory.systemTemp.createTempSync('codex-test-');
    addTearDown(() => dir.deleteSync(recursive: true));
    File('${dir.path}/session.jsonl').writeAsStringSync('''
{"type":"turn_context","payload":{"model":"test-model"}}
{"type":"event_msg","payload":{"type":"task_started"}}
{"type":"event_msg","payload":{"type":"token_count","info":{"last_token_usage":{"total_tokens":250},"model_context_window":1000},"rate_limits":{"primary":{"used_percent":31},"secondary":{"used_percent":45}}}}
{"type":"event_msg","payload":{"type":"task_complete"}}
{"type":"token_count"
''');
    expect(sessionCodex(dir.path, DateTime.now()), {
      'model': 'test-model',
      'task_note': '',
      'context_used': 25,
      'five_hour_used': 31,
      'weekly_used': 45,
    });
  });
}
