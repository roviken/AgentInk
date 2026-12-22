import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'desktop_paths.dart';

typedef Fields = Map<String, dynamic>;

Fields codexRates(Map result, DateTime now) {
  final byId = result['rateLimitsByLimitId'];
  final rates =
      (byId is Map ? byId['codex'] : null) ?? result['rateLimits'] ?? result;
  final out = <String, dynamic>{};
  if (rates is! Map) return out;
  final id = rates['limit_id'] ?? rates['limitId'];
  if (id != null && id != 'codex') return out;
  for (final key in ['primary', 'secondary']) {
    final window = rates[key];
    if (window is! Map) continue;
    final reset = window['resetsAt'] ?? window['resets_at'];
    if (reset is num && reset * 1000 <= now.millisecondsSinceEpoch) continue;
    final used = window['usedPercent'] ?? window['used_percent'];
    if (used is! num || !used.isFinite || used < 0 || used > 100) continue;
    final mins =
        window['windowDurationMins'] ??
        window['window_minutes'] ??
        (key == 'primary' ? 300 : 10080);
    if (mins == 300) out['five_hour_used'] = used;
    if (mins == 10080) out['weekly_used'] = used;
  }
  return out;
}

Future<Fields> liveCodex(String exe) async {
  final proc = await Process.start(
    exe,
    ['app-server'],
    environment: cliEnvironment(),
    workingDirectory: Directory.systemTemp.path,
  );
  unawaited(proc.stderr.drain<void>());
  void send(Map message) =>
      proc.stdin.writeln(jsonEncode({'jsonrpc': '2.0', ...message}));
  Future<Fields> query() async {
    send({
      'id': 1,
      'method': 'initialize',
      'params': {
        'clientInfo': {'name': 'AgentInk', 'version': '1.0.0'},
      },
    });
    await for (final line
        in proc.stdout
            .transform(utf8.decoder)
            .transform(const LineSplitter())) {
      final msg = jsonDecode(line);
      if (msg is! Map || msg['id'] == null) continue;
      if (msg['error'] != null) return {};
      if (msg['id'] == 1) {
        send({'method': 'initialized', 'params': {}});
        send({'id': 2, 'method': 'account/rateLimits/read', 'params': null});
      } else if (msg['id'] == 2 && msg['result'] is Map) {
        return codexRates(msg['result'], DateTime.now());
      }
    }
    return {};
  }

  try {
    return await query().timeout(const Duration(seconds: 12));
  } finally {
    unawaited(proc.stdin.close().catchError((_) {}));
    proc.kill();
  }
}

// Only inspect bounded tails of recent session files, off the UI isolate.
Fields sessionCodex(String root, DateTime now) {
  final dir = Directory(root);
  if (!dir.existsSync()) return {};
  final candidates = <({File file, DateTime modified})>[];
  for (final file
      in dir.listSync(recursive: true, followLinks: false).whereType<File>()) {
    if (file.path.endsWith('.jsonl')) {
      candidates.add((file: file, modified: file.lastModifiedSync()));
    }
  }
  candidates.sort((a, b) => b.modified.compareTo(a.modified));
  final result = <String, dynamic>{};
  for (final entry in candidates.take(8)) {
    final session = <String, dynamic>{};
    try {
      final handle = entry.file.openSync();
      late final String tail;
      try {
        final len = handle.lengthSync(), size = min(len, 2 * 1024 * 1024);
        handle.setPositionSync(len - size);
        tail = utf8.decode(handle.readSync(size), allowMalformed: true);
      } finally {
        handle.closeSync();
      }
      for (final line in const LineSplitter().convert(tail).reversed) {
        if (!line.contains('turn_context') &&
            !line.contains('token_count') &&
            !line.contains('task_')) {
          continue;
        }
        try {
          final event = jsonDecode(line);
          if (event is! Map || event['payload'] is! Map) continue;
          final Map p = event['payload'];
          if (event['type'] == 'turn_context' && p['model'] is String) {
            session['model'] ??= p['model'];
          }
          if (event['type'] != 'event_msg') continue;
          if (p['type'] == 'task_started') {
            session['task_note'] ??= 'Running...';
          }
          if (p['type'] == 'task_complete' || p['type'] == 'turn_aborted') {
            session['task_note'] ??= '';
          }
          if (p['type'] != 'token_count') continue;
          final info = p['info'];
          if (info is Map && info['last_token_usage'] is Map) {
            final used = info['last_token_usage']['total_tokens'],
                limit = info['model_context_window'];
            if (used is num && limit is num && limit > 0) {
              session['context_used'] ??= (used * 100 / limit).clamp(0, 100);
            }
          }
          if (p['rate_limits'] is Map) {
            final rates = codexRates(p['rate_limits'], now);
            for (final e in rates.entries) {
              result.putIfAbsent(e.key, () => e.value);
            }
          }
        } on FormatException {
          continue;
        }
      }
    } on FileSystemException {
      continue;
    }
    if (!result.containsKey('context_used') && !result.containsKey('model')) {
      result.addAll(session);
    }
    if (result.containsKey('weekly_used') &&
        result.containsKey('five_hour_used')) {
      break;
    }
  }
  return result;
}

Future<Fields> readCodex() async {
  final env = Platform.environment;
  final root = env['CODEX_HOME'] ?? "${env['HOME']}/.codex";
  final local = Isolate.run(
    () => sessionCodex('$root/sessions', DateTime.now()),
  ).catchError((_) => <String, dynamic>{});
  final exe = findCli('codex');
  Fields live = {};
  if (exe != null) {
    try {
      live = await liveCodex(exe);
    } on Exception {
      live = {};
    }
  }
  final merged = {...await local, ...live};
  if (merged.isEmpty) throw StateError('请登录 Codex CLI 或在 Codex 中完成一次请求后刷新');
  return merged;
}
