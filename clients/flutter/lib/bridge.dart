import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'display.dart';

class Bridge {
  Process? process;
  bool _closed = false;
  StreamIterator<String>? lines;
  Future<Data> call(String command) async {
    if (command.contains(RegExp(r'[\r\n]'))) throw FormatException('无效指令');
    if (process == null) {
      final path = File(Platform.resolvedExecutable).parent.path;
      process = await Process.start('$path/AgentInkBridge.exe', []);
      if (_closed) {
        process!.kill();
        throw StateError('服务已关闭');
      }
      process!.stderr.drain<void>();
      lines = StreamIterator(
        process!.stdout.transform(utf8.decoder).transform(const LineSplitter()),
      );
    }
    process!.stdin.writeln(command);
    await process!.stdin.flush();
    while (await lines!.moveNext()) {
      final data = jsonDecode(lines!.current) as Data;
      if (data["error"] != null || data["ok"] == false) {
        throw Exception(data["error"] ?? data["message"] ?? "操作失败");
      }
      return data;
    }

    process = null;
    throw StateError('后台服务已退出，请重试');
  }

  void close() {
    _closed = true;
    unawaited(lines?.cancel());
    process?.kill();
    process = null;
  }
}
