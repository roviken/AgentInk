import 'dart:io';

import 'desktop_paths.dart';

const refreshSeconds = [30, 60, 120, 300, 600, 900, 1800, 3600, 0];
String intervalLabel(int seconds) => seconds == 0
    ? '仅手动'
    : seconds < 60
    ? '$seconds 秒'
    : '${seconds ~/ 60} 分钟';

class RefreshSettings {
  RefreshSettings(this.file);
  final File file;
  static RefreshSettings? local() {
    final dir = supportRoot(Platform.environment, mac: Platform.isMacOS);
    return dir == null
        ? null
        : RefreshSettings(File('$dir/AgentInk/refresh-seconds.txt'));
  }

  int load() {
    try {
      final value = int.tryParse(file.readAsStringSync().trim());
      if (value != null && refreshSeconds.contains(value)) return value;
    } on FileSystemException {
      return 300;
    }
    return 300;
  }

  bool save(int seconds) {
    try {
      file.parent.createSync(recursive: true);
      file.writeAsStringSync('$seconds');
      return true;
    } on FileSystemException {
      return false;
    }
  }
}
