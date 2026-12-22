import 'dart:io';

String? supportRoot(Map<String, String> env, {required bool mac}) {
  if (!mac) return env['LOCALAPPDATA'];
  final home = env['HOME'];
  return home == null ? null : '$home/Library/Application Support';
}

List<String> cliFolders(Map<String, String> env, {required bool mac}) {
  final home = env['HOME'];
  final dirs = <String>{
    if (mac && home != null) '$home/.local/bin',
    if (!mac && env['LOCALAPPDATA'] != null) "${env['LOCALAPPDATA']}/agy/bin",
    ...(env['PATH'] ?? '')
        .split(mac ? ':' : ';')
        .map((s) => s.replaceAll('"', '')),
    if (mac) ...[
      '/opt/homebrew/bin',
      '/usr/local/bin',
      '/usr/bin',
      '/bin',
      '/Applications/Codex.app/Contents/Resources',
    ],
    if (mac && home != null) ...[
      '$home/.volta/bin',
      '$home/.npm-global/bin',
      '$home/.bun/bin',
      '$home/Applications/Codex.app/Contents/Resources',
    ],
  };
  return dirs
      .where((s) => mac ? s.startsWith('/') : File(s).isAbsolute)
      .toList();
}

Map<String, String>? cliEnvironment() => Platform.isMacOS
    ? {'PATH': cliFolders(Platform.environment, mac: true).join(':')}
    : null;
String? findCli(String name) {
  for (final dir in cliFolders(Platform.environment, mac: Platform.isMacOS)) {
    final f = File('$dir/$name${Platform.isWindows ? ".exe" : ""}');
    if (f.existsSync() &&
        (!Platform.isMacOS || (f.statSync().mode & 0x49) != 0)) {
      return f.path;
    }
  }
  return null;
}
