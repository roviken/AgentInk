import 'package:agentink/refresh_settings.dart';
import 'package:agentink/agy.dart';
import 'package:agentink/inkframe.dart';

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:agentink/bridge.dart';
import 'package:agentink/main.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class RadioDemo extends InkFrame {
  @override
  Future<void> scan(void Function(ScreenDevice) found) async {
    found((id: 'a', name: 'InkFrame-C4-17F389AD', rssi: -79));
    found((id: 'b', name: 'InkFrame-C3-3A2B1F80', rssi: -55));
    found((id: 'a', name: 'InkFrame-C4-17F389AD', rssi: -72));
  }

  @override
  Future<void> connect(String id, String model, void Function() lost) async {}
}

class Demo extends Bridge {
  @override
  Future<Map<String, dynamic>> call(String command) async => {
    'codex': {
      'model': 'GPT-5',
      'weekly_rem': 72,
      'context_rem': 64,
      'five_hour_rem': 18,
      'task_note': 'Running...',
    },
    'antigravity': {
      'gemini_5h': 72,
      'gemini_weekly': 87,
      'claude_5h': 42,
      'claude_weekly': 12,
    },
  };
}

class MemoryCache extends QuotaCache {
  MemoryCache() : super(File('unused'));
  @override
  Future<Snapshot?> read() async =>
      (at: DateTime(2026, 1, 1, 9, 30), values: {'gemini_5h': 64});
  @override
  Future<void> save(Snapshot snapshot) async {}
}

class Slow extends Demo {
  int requests = 0;
  @override
  Future<Map<String, dynamic>> call(String command) {
    if (command == 'antigravity' && requests++ == 0) {
      return Completer<Map<String, dynamic>>().future;
    }
    return super.call(command);
  }
}

class CounterDemo extends Demo {
  int calls = 0;
  @override
  Future<Map<String, dynamic>> call(String command) {
    if (command == 'antigravity') calls++;
    return super.call(command);
  }
}

void main() {
  test('interval persists and invalid data falls back to five minutes', () {
    final dir = Directory.systemTemp.createTempSync('agentink-interval-');
    final file = File('${dir.path}/seconds');
    addTearDown(() => dir.deleteSync(recursive: true));
    expect(RefreshSettings(file).load(), 300);
    expect(RefreshSettings(file).save(60), isTrue);
    expect(RefreshSettings(file).load(), 60);
    file.writeAsStringSync('-2');
    expect(RefreshSettings(file).load(), 300);
  });
  testWidgets('changing the interval reschedules and manual stops the timer', (
    t,
  ) async {
    t.view.physicalSize = const Size(1200, 800);
    t.view.devicePixelRatio = 1;
    final demo = CounterDemo();
    await t.pumpWidget(MaterialApp(home: Dashboard(backend: demo)));
    await t.pumpAndSettle();
    expect(demo.calls, 1);
    Future<void> choose(String name) async {
      await t.tap(find.byType(DropdownButton<int>));
      await t.pumpAndSettle();
      await t.tap(find.text(name).last);
      await t.pumpAndSettle();
    }

    await choose('1 分钟');
    await t.pump(const Duration(seconds: 58));
    expect(demo.calls, 1);
    await t.pump(const Duration(seconds: 2));
    await t.pumpAndSettle();
    expect(demo.calls, 2);
    await choose('仅手动');
    await t.pump(const Duration(minutes: 10));
    expect(demo.calls, 2);
    await t.tap(find.text('刷新用量'));
    await t.pumpAndSettle();
    expect(demo.calls, 3);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets(
    'a stalled provider does not block scan, partial usage or retry',
    (t) async {
      await t.pumpWidget(
        MaterialApp(
          home: Dashboard(backend: Slow(), cache: MemoryCache()),
        ),
      );
      await t.pump();
      expect(find.textContaining('缓存 01-01 09:30'), findsOneWidget);
      expect(find.textContaining('正在读取 Antigravity'), findsOneWidget);
      expect(
        t
            .widget<FilledButton>(find.widgetWithText(FilledButton, '扫描设备'))
            .onPressed,
        isNotNull,
      );
      await t.pump(const Duration(seconds: 6));
      expect(find.textContaining('6s / 20s'), findsOneWidget);
      await t.pump(const Duration(seconds: 15));
      await t.pump();
      expect(find.textContaining('已过期'), findsOneWidget);
      expect(find.textContaining('Antigravity 读取超时'), findsOneWidget);
      await t.tap(find.text('刷新用量'));
      await t.pumpAndSettle();
      expect(find.textContaining('读取超时'), findsNothing);
      expect(find.textContaining('已更新'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets('dashboard wide and narrow layouts', (t) async {
    const preview = bool.fromEnvironment('PREVIEW');
    if (preview) {
      await t.runAsync(() async {
        for (final entry in {
          'Microsoft YaHei': 'C:/Windows/Fonts/msyh.ttc',
          'Segoe UI': 'C:/Windows/Fonts/segoeuib.ttf',
          'MaterialIcons':
              'build/unit_test_assets/fonts/MaterialIcons-Regular.otf',
        }.entries) {
          final font = FontLoader(entry.key)
            ..addFont(
              Future.value(
                ByteData.sublistView(File(entry.value).readAsBytesSync()),
              ),
            );
          await font.load();
        }
      });
    }
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(1200, 690);
    final key = GlobalKey();
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: appTheme(),
          home: Dashboard(backend: Demo(), radio: RadioDemo()),
        ),
      ),
    );
    await t.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await t.pumpAndSettle();
    expect(find.text('扫描设备'), findsOneWidget);
    await t.tap(find.text('扫描设备'));
    await t.pumpAndSettle();
    expect(find.text('连接'), findsNWidgets(2));
    expect(
      t.getTopLeft(find.text('InkFrame C3')).dy,
      lessThan(t.getTopLeft(find.text('InkFrame C4')).dy),
    );
    expect(t.takeException(), isNull);
    if (preview) {
      await t.runAsync(() async {
        final image =
            await (key.currentContext!.findRenderObject()
                    as RenderRepaintBoundary)
                .toImage();
        File('build/preview.png').writeAsBytesSync(
          (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer
              .asUint8List(),
        );
        image.dispose();
      });
    }
    await t.tap(find.text('连接').first);
    await t.pumpAndSettle();
    expect(find.text('蓝牙已连接'), findsOneWidget);
    await t.tap(find.text('断开'));
    await t.pumpAndSettle();
    expect(find.text('连接'), findsNWidgets(2));
    t.view.physicalSize = const Size(480, 680);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
}
