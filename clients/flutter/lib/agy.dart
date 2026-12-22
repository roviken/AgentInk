import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'desktop_paths.dart';

typedef Quota = Map<String, num>;
typedef Snapshot = ({DateTime at, Quota values});

List<String> usageArgs(String version) {
  final match = RegExp(r'\b(\d+)\.(\d+)\.(\d+)\b').firstMatch(version);
  if (match == null) throw const FormatException('无法识别 agy 版本，请更新官方 CLI');
  final major = int.parse(match[1]!),
      minor = int.parse(match[2]!),
      patch = int.parse(match[3]!);
  if (major > 1 || major == 1 && (minor > 5 || minor == 5 && patch >= 22)) {
    return const ['usage', '--json'];
  }
  if (major == 1 && (minor > 1 || minor == 1 && patch >= 11)) {
    return const [
      '-p',
      '/usage',
      '--output-format',
      'json',
      '--print-timeout',
      '15s',
    ];
  }
  throw const FormatException('请升级 agy 到 1.5.22 或更新版本');
}

Quota parseQuota(String raw) {
  final dynamic root;
  try {
    root = jsonDecode(raw);
  } on FormatException {
    throw const FormatException('agy 输出格式错误，请检查 CLI 登录状态');
  }
  final command = root is Map ? root['command'] : null;
  if (command is! Map ||
      root['status'] != 'SUCCESS' ||
      !['usage', 'quota'].contains(command['name'])) {
    throw const FormatException('未取得额度，请检查 agy 登录状态');
  }
  final data = command['data'];
  final groups = data is Map ? data['groups'] : null;
  final values = <String, num>{};
  if (groups is List) {
    for (final g in groups.whereType<Map>()) {
      final label = g['name'].toString().toLowerCase();
      final family = label.contains('gemini')
          ? 'gemini'
          : label.contains('claude') || label.contains('gpt')
          ? 'claude'
          : null;
      final buckets = g['buckets'];
      if (family == null || buckets is! List) continue;
      for (final b in buckets.whereType<Map>()) {
        final window = b['window'], fraction = b['remaining_fraction'];
        if (!['5h', 'weekly'].contains(window) ||
            fraction is! num ||
            !fraction.isFinite ||
            fraction < 0 ||
            fraction > 1) {
          continue;
        }
        final key = '${family}_$window';
        final percent = (fraction * 1000).round() / 10;
        if (percent < (values[key] ?? 101)) values[key] = percent;
      }
    }
  }
  if (values.isEmpty) throw const FormatException('agy 没有返回可识别的额度分组');
  return values;
}

class QuotaCache {
  QuotaCache(this.file);
  final File file;
  static QuotaCache? local() {
    final dir = supportRoot(Platform.environment, mac: Platform.isMacOS);
    return dir == null
        ? null
        : QuotaCache(File('$dir/AgentInk/antigravity.json'));
  }

  Future<Snapshot?> read() async {
    try {
      if (await file.length() > 4096) return null;
      final obj = jsonDecode(await file.readAsString());
      if (obj is! Map || obj['at'] is! String || obj['values'] is! Map) {
        return null;
      }
      final at = DateTime.tryParse(obj['at']);
      if (at == null || at.isAfter(DateTime.now())) return null;
      final values = <String, num>{};
      for (final key in [
        'gemini_5h',
        'gemini_weekly',
        'claude_5h',
        'claude_weekly',
      ]) {
        final value = obj['values'][key];
        if (value is num && value >= 0 && value <= 100) values[key] = value;
      }
      return values.isEmpty ? null : (at: at.toLocal(), values: values);
    } on FileSystemException {
      return null;
    } on FormatException {
      return null;
    }
  }

  Future<void> save(Snapshot snapshot) async {
    await file.parent.create(recursive: true);
    final tmp = File('${file.path}.$pid.tmp');
    await tmp.writeAsString(
      jsonEncode({
        'at': snapshot.at.toUtc().toIso8601String(),
        'values': snapshot.values,
      }),
      flush: true,
    );
    await tmp.rename(file.path);
  }
}

class Agy {
  Process? _active;
  bool _closed = false;
  String? _exe;
  List<String>? _args;
  Future<String> _run(List<String> args, Duration timeout) async {
    if (_closed) throw StateError('已停止查询');
    final p = await Process.start(
      _exe!,
      args,
      environment: cliEnvironment(),
      workingDirectory: Directory.systemTemp.path,
    );
    if (_closed) {
      p.kill();
      throw StateError('已停止查询');
    }
    _active = p;
    unawaited(p.stdin.close());
    unawaited(p.stderr.drain<void>());
    try {
      final lines = p.stdout.transform(utf8.decoder).join();
      final result = await Future.wait<Object>([p.exitCode, lines])
          .timeout(timeout);
      if (result.first != 0) throw StateError('agy 查询失败，请检查 CLI 登录状态和网络');
      return result.last as String;
    } on TimeoutException {
      p.kill();
      rethrow;
    } finally {
      _active = null;
    }
  }

  Future<Quota> read() async {
    _exe ??= findCli('agy');
    if (_exe == null) throw StateError('请安装并登录 Antigravity CLI（agy）');
    _args ??= usageArgs(await _run(['--version'], const Duration(seconds: 3)));
    return parseQuota(await _run(_args!, const Duration(seconds: 16)));
  }

  void close() {
    _closed = true;
    _active?.kill();
  }
}
