import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:superfluidflutter/superfluidflutter.dart';

import 'session.dart';

/// Where the digits sit, shared by the painter and the physics.
class FaceLayout {
  FaceLayout(Size size, EdgeInsets padding) {
    const gap = 54.0;
    final top = padding.top + 26;
    final bottom = size.height - padding.bottom - 190;
    final room = math.max(120.0, bottom - top);
    // Digits are about 0.72 as tall and 0.62 as wide as the font size.
    font = math.min((size.width - 36) / 1.25, (room - gap) / 2 / 0.72);
    row = font * 0.72;
    final height = row * 2 + gap;
    final start = top + (room - height) / 2;
    minutes = start + row;
    seconds = start + height;
    ruler = start + row + gap / 2;
    area = Rect.fromLTRB(0, start, size.width, start + height);
  }

  late final double font, row, minutes, seconds, ruler;
  late final Rect area;
}

/// Huge digits filled with colored liquid that drains as time passes.
class FacePainter extends CustomPainter {
  FacePainter(this.session, this.field, this.layout, this.memory)
    : super(repaint: field);

  final Session session;
  final DropField field;
  final FaceLayout layout;
  final FaceMemory memory;

  static const background = Color(0xff08080b);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(background, BlendMode.src);
    memory.update(session, field.time);
    final colors = memory.colors;
    final area = layout.area;
    final gradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: colors,
    ).createShader(area);

    // Light behind the digits, so the darkness has some depth.
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader =
            RadialGradient(
              colors: [
                colors[1].withValues(alpha: 0.13),
                colors[2].withValues(alpha: 0.05),
                colors[2].withValues(alpha: 0),
              ],
              stops: const [0, 0.5, 1],
            ).createShader(
              Rect.fromCircle(
                center: area.center,
                radius: area.longestSide * 0.7,
              ),
            ),
    );

    // Empty glass first, then the liquid up to its level.
    _digits(canvas, size, Paint()..color = const Color(0xff24242c));
    final level = area.bottom - area.height * memory.level;
    final wave = Path()..moveTo(0, size.height);
    final swell = 7 * math.min(1.0, (1 - memory.level) * 30);
    for (var x = 0.0; x <= size.width + 6; x += 6) {
      final y =
          math.sin(x / 47 + field.time * 1.7) * swell +
          math.sin(x / 23 - field.time * 2.3) * swell * 0.4;
      wave.lineTo(x, level + y - (memory.level >= 1 ? 60 : 0));
    }
    wave
      ..lineTo(size.width + 6, size.height)
      ..close();
    canvas.save();
    canvas.clipPath(wave);
    _digits(canvas, size, Paint()..shader = gradient);
    canvas.restore();
    _ruler(canvas, size, colors);
  }

  void _digits(Canvas canvas, Size size, Paint paint) {
    // White digits in a layer become a mask for one fill across all four.
    canvas.saveLayer(layout.area.inflate(14), Paint());
    final cell = layout.font * 0.625;
    for (var i = 0; i < 4; i++) {
      final baseline = i < 2 ? layout.minutes : layout.seconds;
      final x = size.width / 2 + (i.isEven ? -cell : 0);
      final box = Rect.fromLTRB(
        x - 6,
        baseline - layout.row - 12,
        x + cell + 6,
        baseline + 12,
      );
      canvas.save();
      canvas.clipRect(box);
      final slot = memory.slots[i];
      final t = slot.at(field.time);
      final travel = layout.row + 34;
      if (t < 1) {
        _glyph(canvas, slot.from, x, cell, baseline + travel * t);
      }
      _glyph(canvas, slot.to, x, cell, baseline - travel * (1 - t));
      canvas.restore();
    }
    canvas.drawRect(
      layout.area.inflate(14),
      paint..blendMode = BlendMode.srcIn,
    );
    canvas.restore();
  }

  void _glyph(Canvas canvas, int digit, double x, double cell, double y) {
    final glyph = memory.glyph(digit, layout.font);
    glyph.paint(
      canvas,
      Offset(
        x + (cell - glyph.width) / 2,
        y - glyph.computeDistanceToActualBaseline(TextBaseline.alphabetic),
      ),
    );
  }

  void _ruler(Canvas canvas, Size size, List<Color> colors) {
    // One tick per second. Fine lines show the glass bending best.
    final width = math.min(size.width - 52, layout.font * 1.22);
    final left = (size.width - width) / 2;
    final now = session.elapsed.inMilliseconds / 1000 % 60;
    for (var i = 0; i < 60; i++) {
      final f = i / 59;
      final near = math.exp(-math.pow((i - now) / 2.2, 2));
      final tall = (i % 5 == 0 ? 9.0 : 5.0) + (session.running ? 7 * near : 0);
      final color = Color.lerp(
        Color.lerp(colors[0], colors[1], f)!,
        const Color(0xff3a3a45),
        i <= now && !session.fresh ? 0 : 1,
      )!;
      final x = left + width * f;
      canvas.drawLine(
        Offset(x, layout.ruler - tall),
        Offset(x, layout.ruler + tall),
        Paint()
          ..color = color
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(FacePainter oldDelegate) => true;
}

/// One rolling digit.
class DigitSlot {
  int from = 0;
  int to = 0;
  double start = -10;

  static const _curve = LiquidCurve(damping: 0.62, cycles: 1.4);

  double at(double time) =>
      _curve.transform(((time - start) / 0.62).clamp(0, 1));
}

/// What the face remembers between frames.
class FaceMemory {
  final List<DigitSlot> slots = List.generate(4, (_) => DigitSlot());
  final Map<(int, double), TextPainter> _glyphs = {};
  List<Color> colors = Mood.ember.colors;
  double level = 1;
  double? _last;

  void update(Session session, double time) {
    final dt = _last == null ? 1.0 : time - _last!;
    final first = _last == null;
    _last = time;
    final ease = first ? 1.0 : 1 - math.exp(-4 * dt);
    colors = [
      for (final (i, c) in session.mood.colors.indexed)
        Color.lerp(colors[i], c, ease)!,
    ];
    level += (1 - session.progress - level) * ease;
    if (level > 0.9995) level = 1;
    final s = session.secondsLeft;
    final m = s ~/ 60;
    for (final (i, digit) in [
      m ~/ 10 % 10,
      m % 10,
      s % 60 ~/ 10,
      s % 10,
    ].indexed) {
      final slot = slots[i];
      if (slot.to == digit) continue;
      slot
        ..from = slot.to
        ..to = digit
        ..start = first ? -10 : time;
    }
  }

  TextPainter glyph(int digit, double font) =>
      _glyphs[(digit, font)] ??= TextPainter(
        text: TextSpan(
          text: '$digit',
          style: TextStyle(
            fontSize: font,
            height: 1,
            fontWeight: FontWeight.w800,
            color: const Color(0xffffffff),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

  void dispose() {
    for (final glyph in _glyphs.values) {
      glyph.dispose();
    }
  }
}

/// Calls [onTick] with the seconds since the last frame.
class FrameLoop extends StatefulWidget {
  const FrameLoop({super.key, required this.onTick, required this.child});

  final void Function(double dt) onTick;
  final Widget child;

  @override
  State<FrameLoop> createState() => _FrameLoopState();
}

class _FrameLoopState extends State<FrameLoop>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((now) {
      final dt = (now - _last).inMicroseconds / 1e6;
      _last = now;
      widget.onTick(dt);
    })..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
