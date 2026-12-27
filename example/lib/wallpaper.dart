import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Painted wallpapers, so the app ships without image files.
enum Scene {
  dusk('Dusk', dark: false),
  lagoon('Lagoon', dark: false),
  night('Night', dark: true);

  const Scene(this.label, {required this.dark});

  final String label;
  final bool dark;
}

class Wallpaper extends StatelessWidget {
  const Wallpaper(this.scene, {super.key});

  final Scene scene;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(painter: _ScenePainter(scene), size: Size.infinite),
  );
}

typedef _Palette = ({List<Color> sky, Color orb, List<(Color, Color)> layers});

const Map<Scene, _Palette> _palettes = {
  Scene.dusk: (
    sky: [Color(0xff4a6fc4), Color(0xffd98fb0), Color(0xffffc08a)],
    orb: Color(0xfffff1d0),
    layers: [
      (Color(0xffe8836f), Color(0xffd2607a)),
      (Color(0xffb84a78), Color(0xff8f3a7c)),
      (Color(0xff73347f), Color(0xff4c2a72)),
      (Color(0xff3c2466), Color(0xff241a4d)),
    ],
  ),
  Scene.lagoon: (
    sky: [Color(0xffbfe9f2), Color(0xff7fd4dc), Color(0xff43b6c6)],
    orb: Color(0xffffffff),
    layers: [
      (Color(0xff36b3bd), Color(0xff1f97ab)),
      (Color(0xff1b8ba3), Color(0xff13718f)),
      (Color(0xffffb27d), Color(0xffff8f6b)),
      (Color(0xff0f5f80), Color(0xff0b4566)),
    ],
  ),
  Scene.night: (
    sky: [Color(0xff070b1f), Color(0xff122450), Color(0xff1d4a78)],
    orb: Color(0xffdce8ff),
    layers: [
      (Color(0xff1f7f86), Color(0xff1a4f78)),
      (Color(0xff3b3c94), Color(0xff2a2a6a)),
      (Color(0xff1b2656), Color(0xff121a40)),
      (Color(0xff0e1433), Color(0xff080b1e)),
    ],
  ),
};

class _ScenePainter extends CustomPainter {
  const _ScenePainter(this.scene);

  final Scene scene;

  @override
  void paint(Canvas canvas, Size size) {
    final palette = _palettes[scene]!;
    final all = Offset.zero & size;
    canvas.drawRect(
      all,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: palette.sky,
        ).createShader(all),
    );
    final unit = size.shortestSide;
    if (scene == Scene.night) {
      final random = math.Random(7);
      for (var i = 0; i < 90; i++) {
        canvas.drawCircle(
          Offset(
            random.nextDouble() * size.width,
            random.nextDouble() * size.height * 0.55,
          ),
          0.5 + random.nextDouble() * 1.1,
          Paint()
            ..color = Color.fromRGBO(
              255,
              255,
              255,
              0.25 + random.nextDouble() * 0.6,
            ),
        );
      }
    }
    final orb = Offset(size.width * 0.72, size.height * 0.26);
    final glow = Rect.fromCircle(center: orb, radius: unit * 0.55);
    canvas.drawRect(
      glow,
      Paint()
        ..shader = RadialGradient(
          colors: [
            palette.orb.withValues(alpha: 0.55),
            palette.orb.withValues(alpha: 0),
          ],
        ).createShader(glow),
    );
    canvas.drawCircle(orb, unit * 0.12, Paint()..color = palette.orb);
    for (final (i, (top, bottom)) in palette.layers.indexed) {
      final base = size.height * (0.44 + 0.155 * i);
      final swell = size.height * (0.055 - 0.006 * i);
      double y(double x) {
        final t = x / unit;
        return base +
            math.sin(t * (2.1 + i * 0.5) + i * 1.9) * swell +
            math.sin(t * (4.7 - i * 0.6) + i * 0.7) * swell * 0.35;
      }

      final path = Path()..moveTo(0, y(0));
      for (var x = 6.0; x < size.width + 6; x += 6) {
        path.lineTo(x, y(x));
      }
      path
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close();
      final area = Rect.fromLTRB(
        0,
        base - swell,
        size.width,
        base + size.height * 0.3,
      );
      canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [top, bottom],
          ).createShader(area),
      );
    }
  }

  @override
  bool shouldRepaint(_ScenePainter oldDelegate) => scene != oldDelegate.scene;
}
