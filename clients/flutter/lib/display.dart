import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

typedef Data = Map<String, dynamic>;

num? remaining(Data data, String key) {
  final rem = data['${key}_rem'], used = data['${key}_used'];
  if (rem is num) return rem.clamp(0, 100);
  return used is num ? 100 - used.clamp(0, 100) : null;
}

Uint8List pack(Uint8List rgba) {
  if (rgba.length != 400 * 300 * 4) {
    throw ArgumentError('Expected 400 × 300 RGBA');
  }
  final bytes = Uint8List(30000);
  for (int i = 0; i < 120000; i++) {
    final green = rgba[i * 4 + 1];
    final red = rgba[i * 4] - green > 44;
    if (!red && green >= 168) continue;
    bytes[(red ? 15000 : 0) + (i >> 3)] |= 128 >> (i % 8);
  }
  return bytes;
}

class Display extends CustomPainter {
  Display(this.codex, this.ag, this.time, {this.stale = false});
  final bool stale;
  final Data codex, ag;
  final String time;
  static const ink = Colors.black, alert = Color(0xffba2929);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    void label(
      String value,
      double x,
      double y,
      double font, {
      Color color = ink,
      double width = 176,
      bool right = false,
    }) {
      final p = TextPainter(
        text: TextSpan(
          text: value,
          style: TextStyle(
            color: color,
            fontSize: font,
            fontFamily: 'Segoe UI',
            fontFamilyFallback: ['Helvetica Neue', 'PingFang SC'],
            fontWeight: FontWeight.w600,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: width);
      p.paint(canvas, Offset(right ? x - p.width : x, y));
      p.dispose();
    }

    void box(double x, double y, double w, double h, Color c) =>
        canvas.drawRect(Rect.fromLTWH(x, y, w, h), Paint()..color = c);
    void bar(double x, double y, String title, dynamic raw) {
      final n = raw is num ? raw.clamp(0, 100).round() : null;
      final c = n != null && n <= 20 ? alert : ink;
      label(title, x, y, 14);
      label(n == null ? '—' : '$n%', x + 172, y, 14, color: c, right: true);
      box(x, y + 23, 172, 10, ink);
      box(x + 1, y + 24, 170, 8, Colors.white);
      if (n != null) box(x + 2, y + 25, 168 * n / 100, 6, c);
    }

    label('AgentInk', 12, 6, 21, color: alert);
    label(time, 388, 10, 14, right: true);
    box(12, 38, 376, 2, ink);
    box(199, 50, 1, 236, ink);
    label('Codex', 12, 47, 19);
    label('Antigravity', 212, 47, 19);
    if (stale) label('Cached', 388, 53, 12, right: true, color: alert);
    label(codex['model'] ?? '—', 12, 77, 13);
    bar(12, 106, 'Context', remaining(codex, 'context'));
    bar(12, 154, '5H', remaining(codex, 'five_hour'));
    bar(12, 202, 'Weekly', remaining(codex, 'weekly'));
    label(codex['task_note'] ?? '', 12, 254, 14);
    bar(212, 80, 'Gemini · 5H', ag['gemini_5h']);
    bar(212, 130, 'Weekly', ag['gemini_weekly']);
    bar(212, 190, 'Claude / GPT · 5H', ag['claude_5h']);
    bar(212, 240, 'Weekly', ag['claude_weekly']);
  }

  @override
  bool shouldRepaint(Display old) => true;
}
