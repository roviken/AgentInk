import 'refresh_settings.dart';
import 'agy.dart';
import 'inkframe.dart';

import 'dart:async';
import 'dart:io';

import 'codex.dart';

import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'bridge.dart';
import 'display.dart';

const ink = Color(0xff202329),
    muted = Color(0xff686e77),
    line = Color(0xffe2e3e4),
    accent = Color(0xffcf4036);
const hint = TextStyle(fontSize: 13, color: muted);
const heading = TextStyle(
  fontSize: 19,
  fontWeight: FontWeight.w700,
  color: ink,
);
ThemeData appTheme() => ThemeData(
  fontFamily: Platform.isMacOS ? 'PingFang SC' : 'Microsoft YaHei',
  colorScheme: ColorScheme.fromSeed(seedColor: ink)
      .copyWith(primary: ink, onPrimary: Colors.white),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      minimumSize: const Size(0, 46),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
  ),
  scaffoldBackgroundColor: const Color(0xfff6f6f4),
);
void main() => runApp(
  MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'AgentInk',
    theme: appTheme(),
    home: const Dashboard(),
  ),
);

class Dashboard extends StatefulWidget {
  const Dashboard({super.key, this.backend, this.radio, this.cache});
  final InkFrame? radio;
  final QuotaCache? cache;
  final Bridge? backend;
  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  final agy = Agy();
  late final cache =
      widget.cache ?? (widget.backend == null ? QuotaCache.local() : null);
  DateTime? agAt;
  bool cached = false;
  bool cacheFailed = false;
  Future<void> restore() async {
    final snapshot = await cache?.read();
    if (!mounted || snapshot == null || agAt != null) return;
    setState(() {
      ag = snapshot.values;
      agAt = snapshot.at;
      cached = true;
      time = stamp(snapshot.at);
    });
  }

  String stamp(DateTime value) => value.toString().substring(5, 16);

  late final panel = widget.radio ?? InkFrame();
  ScreenDevice? active;
  String? pairing;
  bool scanning = false, scanned = false;
  bool get connected => active != null;
  Data codex = {}, ag = {};
  final devices = <String, ScreenDevice>{};
  String status = '', time = '等待刷新';
  bool busy = false, auto = false;
  late final settings = widget.backend == null ? RefreshSettings.local() : null;
  late int interval = settings?.load() ?? 300;
  bool settingFailed = false;
  Timer? timer, elapsedTimer;
  void schedule() {
    timer?.cancel();
    if (interval > 0) {
      timer = Timer.periodic(Duration(seconds: interval), (_) => refresh());
    }
  }

  void changeInterval(int? value) {
    if (value == null || value == interval) return;
    setState(() {
      interval = value;
      settingFailed = settings?.save(value) == false;
      schedule();
    });
  }

  int elapsed = 0;

  Display get display => Display(codex, ag, time, stale: cached);
  @override
  void initState() {
    super.initState();
    unawaited(restore());
    refresh();
    schedule();
  }

  @override
  void dispose() {
    timer?.cancel();
    elapsedTimer?.cancel();
    unawaited(panel.close());
    agy.close();

    super.dispose();
  }

  Future<void> run(String title, Future<String> Function() action) async {
    if (busy) return;
    setState(() {
      busy = true;
      status = '$title…';
    });
    try {
      status = await action();
    } catch (e) {
      status = e.toString();
    }
    if (mounted) {
      setState(() {
        busy = false;
      });
    }
  }

  final pending = <String>{};
  final failures = <String, String>{};
  bool get reading => pending.isNotEmpty;
  String get usageStatus => [
    if (reading) '正在读取 ${pending.join('、')} · ${elapsed}s / 20s',
    if (agAt != null)
      'Antigravity · ${cached ? (failures.containsKey("Antigravity") ? "已过期" : "缓存") : "已更新"} ${stamp(agAt!)}',
    if (cacheFailed) '本次额度未能写入本地缓存',
    ...failures.values,
  ].join('\n');

  Future<void> refresh() async {
    if (reading || busy) return;
    const names = {'codex': 'Codex', 'antigravity': 'Antigravity'};
    setState(() {
      pending.addAll(names.values);
      failures.clear();
      elapsed = 0;

      elapsedTimer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (mounted) setState(() => elapsed = t.tick);
      });
    });
    await Future.wait(
      names.entries.map((entry) async {
        final source = entry.key;
        final name = entry.value;
        // A delayed response must never be consumed by the next command.
        final backend = widget.backend;
        final worker =
            backend ??
            (source == 'codex' && Platform.isWindows ? Bridge() : null);
        try {
          final Data data;
          if (worker == null && source == 'codex') {
            data = await readCodex().timeout(const Duration(seconds: 20));
          } else if (worker == null) {
            data = await agy.read().timeout(const Duration(seconds: 20));
          } else {
            final response = await worker
                .call(source)
                .timeout(const Duration(seconds: 20));
            data = response[source] as Data;
          }
          if (!mounted) return;
          if (source == 'codex') {
            codex = data;
          } else {
            ag = data;
            cached = false;
            agAt = DateTime.now();
            cacheFailed = false;
            if (cache != null) {
              unawaited(
                cache!
                    .save((at: agAt!, values: data.cast<String, num>()))
                    .catchError((Object e) {
                      if (mounted) setState(() => cacheFailed = true);
                    }),
              );
            }
          }
          time = stamp(DateTime.now());
        } on TimeoutException {
          failures[name] = '$name 读取超时，请刷新重试';
        } catch (e) {
          failures[name] = '$name · $e';
        } finally {
          if (backend == null) worker?.close();
          if (source == 'antigravity' &&
              failures.containsKey(name) &&
              ag.isNotEmpty) {
            cached = true;
          }
          if (mounted) {
            setState(() {
              pending.remove(name);
              if (pending.isEmpty) elapsedTimer?.cancel();
            });
          }
        }
      }),
    );
    if (mounted && auto && !busy && failures.isEmpty) await run('发送画面', send);
  }

  Future<String> send() async {
    final recorder = ui.PictureRecorder();
    display.paint(Canvas(recorder), const Size(400, 300));
    final picture = recorder.endRecording();
    final image = await picture.toImage(400, 300);
    picture.dispose();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    final planes = pack(bytes!.buffer.asUint8List());
    return panel.send(planes, (msg) {
      if (mounted) setState(() => status = msg);
    });
  }

  Future<String> scan() async {
    setState(() {
      devices.clear();
      scanning = true;
      scanned = false;
    });
    try {
      await panel.scan((d) {
        if (mounted && scanning && devices[d.id] != d) {
          setState(() => devices[d.id] = d);
        }
      });
      scanned = true;
      return '';
    } finally {
      scanning = false;
    }
  }

  Future<String> connectDevice(ScreenDevice d) async {
    setState(() => pairing = d.id);
    try {
      await panel.connect(d.id, d.name, () {
        if (mounted) {
          setState(() {
            active = null;
            auto = false;
            status = '蓝牙已断开，请重新连接';
          });
        }
      });
      if (!mounted) {
        await panel.close();
        return '';
      }
      active = d;
      return '';
    } finally {
      pairing = null;
    }
  }

  Future<String> disconnect() async {
    try {
      await panel.close();
    } finally {
      active = null;
      auto = false;
    }
    return '';
  }

  Widget deviceRow(ScreenDevice d) {
    final isInkFrame =
        d.name.startsWith('InkFrame-C3-') || d.name.startsWith('InkFrame-C4-');
    final c4 = isInkFrame
        ? d.name.startsWith('InkFrame-C4-')
        : panel.canlayFourColor;
    final c3 = !c4;
    final linked = active?.id == d.id;
    final level = d.rssi;
    final strength = level == null || level >= 0
        ? '信号未知'
        : level >= -60
        ? '强'
        : level >= -75
        ? '中'
        : '弱';
    const green = Color(0xff187652);
    return Tooltip(
      message: '${d.name}\n${d.id}',
      waitDuration: const Duration(milliseconds: 600),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 13, 8, 13),
        decoration: BoxDecoration(
          color: linked ? const Color(0xfff0faf5) : const Color(0xfff7f8f9),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: linked ? const Color(0xffbfdfd1) : line),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: ink, width: 2),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final color in [
                    ink,
                    accent,
                    if (!c3) const Color(0xffefb728),
                  ])
                    Container(
                      width: 6,
                      height: 14,
                      margin: const EdgeInsets.symmetric(horizontal: 1),
                      color: color,
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isInkFrame ? (c3 ? 'InkFrame C3' : 'InkFrame C4') : d.name,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    isInkFrame ? d.name.split('-').last : 'Canlay907 BLE',
                    style: const TextStyle(
                      color: muted,
                      fontSize: 12,
                      letterSpacing: 1,
                      fontFamilyFallback: ['Microsoft YaHei', 'PingFang SC'],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          '${c3 ? "三色" : "四色"}  ·  ${linked
                              ? "已连接"
                              : strength == "信号未知"
                              ? strength
                              : "$strength  $level dBm"}',
                          style: TextStyle(
                            color: linked ? green : muted,
                            fontSize: 12,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (!isInkFrame) ...[
                        const SizedBox(width: 8),
                        InkWell(
                          onTap: busy
                              ? null
                              : () => setState(
                                    () => panel.canlayFourColor =
                                        !panel.canlayFourColor,
                                  ),
                          child: Text(
                            c4 ? '切为三色' : '切为四色',
                            style: const TextStyle(
                              color: accent,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            if (pairing == d.id)
              const Padding(
                padding: EdgeInsets.all(12),
                child: SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            else
              TextButton(
                style: TextButton.styleFrom(
                  backgroundColor: linked ? Colors.transparent : Colors.white,
                  foregroundColor: linked ? muted : ink,
                  side: const BorderSide(color: line),
                  minimumSize: const Size(54, 34),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                onPressed: busy
                    ? null
                    : () => linked
                          ? run('断开设备', disconnect)
                          : run('连接设备', () => connectDevice(d)),
                child: Text(linked ? '断开' : '连接'),
              ),
          ],
        ),
      ),
    );
  }

  Widget controls() {
    final ready = connected && (codex.isNotEmpty || ag.isNotEmpty);
    final rows = devices.values.toList();
    int signal(ScreenDevice d) => (d.rssi ?? 0) < 0 ? d.rssi! : -999;
    if (!scanning) {
      rows.sort((a, b) {
        final cmp = signal(b).compareTo(signal(a));
        return cmp != 0 ? cmp : a.name.compareTo(b.name);
      });
    }
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: line),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.bluetooth_rounded, color: ink, size: 22),
              const SizedBox(width: 6),
              const Expanded(child: Text('蓝牙设备', style: heading)),
              if (!connected && (scanning || scanned || rows.isNotEmpty))
                TextButton.icon(
                  onPressed: busy ? null : () => run('扫描设备', scan),
                  icon: const Icon(Icons.refresh, size: 16),
                  label: Text(scanning ? '扫描中' : '重新扫描'),
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (active != null)
            deviceRow(active!)
          else if (rows.isNotEmpty) ...[
            Text('发现 ${rows.length} 台 InkFrame', style: hint),
            const SizedBox(height: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 222),
              child: ListView.separated(
                primary: false,
                shrinkWrap: true,
                itemCount: rows.length,
                itemBuilder: (_, i) => deviceRow(rows[i]),
                separatorBuilder: (_, i) => const SizedBox(height: 8),
              ),
            ),
          ] else ...[
            if (scanned)
              const Text(
                '未发现 InkFrame',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            Text(
              scanning
                  ? '正在查找附近的墨水屏…'
                  : scanned
                  ? '请确认蓝牙已开启，墨水屏已通电且未连接其他设备。'
                  : '开启 InkFrame 墨水屏，扫描附近的 C3 或 C4 设备。',
              style: hint,
            ),
            if (!scanning && !scanned) ...[
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: busy ? null : () => run('扫描设备', scan),
                icon: const Icon(Icons.radar, size: 18),
                label: const Text('扫描设备'),
              ),
            ],
          ],
          if (scanning) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(minHeight: 2, color: accent),
          ],
          const Divider(height: 28, color: line),
          Row(
            children: [
              const Expanded(
                child: Text(
                  '刷新间隔',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
                ),
              ),
              DropdownButtonHideUnderline(
                child: DropdownButton<int>(
                  value: interval,
                  borderRadius: BorderRadius.circular(12),
                  onChanged: changeInterval,
                  items: [
                    for (final seconds in refreshSeconds)
                      DropdownMenuItem(
                        value: seconds,
                        child: Text(
                          intervalLabel(seconds),
                          style: const TextStyle(fontSize: 14),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (settingFailed) const Text('间隔未能保存，本次运行仍然生效', style: hint),
          Row(
            children: [
              const Expanded(
                child: Text(
                  '自动发送',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
                ),
              ),
              Switch.adaptive(
                value: auto,
                onChanged: busy || !ready
                    ? null
                    : (v) => setState(() => auto = v),
              ),
            ],
          ),
          Text(interval == 0 ? '手动刷新两项用量成功后发送' : '两项用量均刷新成功后发送', style: hint),
          const SizedBox(height: 16),
          actionOrDisabled(ready),
          const SizedBox(height: 18),
          if (busy && !scanning)
            const LinearProgressIndicator(minHeight: 2, color: accent),
          const SizedBox(height: 6),
          if (!scanning && status.isNotEmpty)
            SelectableText(status, style: hint),
          if (usageStatus.isNotEmpty) Text(usageStatus, style: hint),
        ],
      ),
    );
  }

  Widget actionOrDisabled(bool ready) => FilledButton.icon(
    style: FilledButton.styleFrom(backgroundColor: accent),
    onPressed: busy || !ready ? null : () => run('发送画面', send),
    icon: const Icon(Icons.send_rounded, size: 17),
    label: const Text('发送画面'),
  );

  Widget preview() => Column(
    children: [
      Row(
        children: [
          const Text('画面预览', style: heading),
          const Spacer(),
          TextButton.icon(
            onPressed: busy || reading ? null : refresh,
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('刷新用量'),
          ),
        ],
      ),
      const SizedBox(height: 12),
      ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: CustomPaint(
          painter: const GridPaperBackground(),
          child: Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 38),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 448),
              child: AspectRatio(
                aspectRatio: 448 / 348,
                child: FittedBox(
                  child: Container(
                    padding: const EdgeInsets.all(23),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xff383b41), Color(0xff191b1e)],
                      ),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: const Color(0xff16181a)),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x34000000),
                          blurRadius: 22,
                          offset: Offset(0, 13),
                        ),
                        BoxShadow(
                          color: Color(0x40000000),
                          blurRadius: 3,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: CustomPaint(
                        size: const Size(400, 300),
                        painter: display,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: 16),
      const Wrap(
        spacing: 16,
        children: [
          Text('4.2 英寸   /   400 × 300 px', style: hint),
          Text('●  余量 ≤ 20%', style: TextStyle(color: accent, fontSize: 13)),
        ],
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    return Scaffold(
      body: Column(
        children: [
          Container(
            color: Colors.white,
            height: 72,
            padding: EdgeInsets.symmetric(horizontal: wide ? 44 : 14),
            child: Row(
              children: [
                Image.asset('logo.png', width: 38),
                const SizedBox(width: 10),
                const Text(
                  'AgentInk',
                  style: TextStyle(
                    fontSize: 23,
                    fontFamilyFallback: ['Segoe UI', 'Helvetica Neue'],
                    fontWeight: FontWeight.w800,
                    letterSpacing: -.8,
                  ),
                ),
                const Spacer(),
                ...[
                  Icon(
                    Icons.circle,
                    size: 8,
                    color: connected ? Colors.green : muted,
                  ),
                  const SizedBox(width: 7),
                  Text(connected ? '蓝牙已连接' : '未连接', style: hint),
                ],
              ],
            ),
          ),
          const Divider(height: 1, color: line),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(wide ? 36 : 16),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: wide ? 1100 : 640),
                  child: wide
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: preview()),
                            const SizedBox(width: 32),
                            SizedBox(width: 350, child: controls()),
                          ],
                        )
                      : Column(
                          children: [
                            preview(),
                            const SizedBox(height: 24),
                            controls(),
                          ],
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class GridPaperBackground extends CustomPainter {
  const GridPaperBackground();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xffe9eae8),
    );
    final dots = Paint()..color = const Color(0xffcdd0cd);
    for (double x = 10; x < size.width; x += 18) {
      for (double y = 10; y < size.height; y += 18) {
        canvas.drawCircle(Offset(x, y), .95, dots);
      }
    }
  }

  @override
  bool shouldRepaint(GridPaperBackground old) => false;
}
