import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Scenes with fine lines and texture, which show the glass bending them.
/// See the NOTICE file for where the photo and the pearl shader come from.
enum Scene {
  lagoon('Lagoon', dark: false, darkSky: true),
  pearl('Pearl', dark: false),
  dusk('Dusk', dark: false),
  night('Night', dark: true, darkSky: true),
  plain('Plain', dark: true, darkSky: true);

  const Scene(this.label, {required this.dark, this.darkSky = false});

  final String label;
  final bool dark;

  /// Whether the clock at the top needs light text.
  final bool darkSky;
}

class Wallpaper extends StatelessWidget {
  const Wallpaper(this.scene, {super.key, required this.scroll});

  final Scene scene;

  /// The scene drifts slower than this list, so it slides under the glass.
  final ScrollController scroll;

  static ui.Image? _photo;
  static ui.FragmentProgram? _pearl;

  /// Loads the photo and the shader. Painted scenes stand in without them.
  static Future<void> load() async {
    try {
      final data = await rootBundle.load('assets/lagoon.webp');
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      _photo = (await codec.getNextFrame()).image;
      _pearl = await ui.FragmentProgram.fromAsset('shaders/pearl.frag');
    } catch (error) {
      debugPrint('Using painted wallpapers: $error');
    }
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: ClipRect(
      child: CustomPaint(
        painter: _ScenePainter(scene, scroll),
        size: Size.infinite,
      ),
    ),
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
  Scene.pearl: (
    sky: [Color(0xfff4ead9), Color(0xffcbb39a), Color(0xff8a7a86)],
    orb: Color(0xffffffff),
    layers: [
      (Color(0xffb79a7c), Color(0xff7d6357)),
      (Color(0xffd9cdbf), Color(0xff94888f)),
      (Color(0xff5c6b85), Color(0xff333c55)),
      (Color(0xff232338), Color(0xff14131f)),
    ],
  ),
  // Drawn as one flat color.
  Scene.plain: (
    sky: [Color(0xff0b0b0e), Color(0xff0b0b0e), Color(0xff0b0b0e)],
    orb: Color(0xff0b0b0e),
    layers: [],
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
  _ScenePainter(this.scene, this.scroll) : super(repaint: scroll);

  final Scene scene;
  final ScrollController scroll;

  static const _drift = 90.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (scene == Scene.plain) {
      canvas.drawColor(const Color(0xff0b0b0e), BlendMode.src);
      return;
    }
    final offset = scroll.hasClients ? scroll.offset : 0.0;
    final drift = (offset * 0.22).clamp(-24.0, _drift - 24) + 24;
    final photo = Wallpaper._photo;
    final pearl = Wallpaper._pearl;
    if (scene == Scene.lagoon && photo != null) {
      final area = Size(size.width, size.height + _drift);
      final source = Size(photo.width.toDouble(), photo.height.toDouble());
      final fit = applyBoxFit(BoxFit.cover, source, area);
      canvas.drawImageRect(
        photo,
        Alignment.center.inscribe(fit.source, Offset.zero & source),
        Offset(0, -drift) & area,
        Paint()..filterQuality = FilterQuality.medium,
      );
      return;
    }
    if ((scene == Scene.pearl || scene == Scene.night) && pearl != null) {
      final shader = pearl.fragmentShader()
        ..setFloat(0, size.width)
        ..setFloat(1, size.height)
        ..setFloat(2, scene.dark ? 1 : 0)
        ..setFloat(3, drift / _drift * 1.4 - 0.7);
      canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
      return;
    }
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
  bool shouldRepaint(_ScenePainter oldDelegate) =>
      scene != oldDelegate.scene || scroll != oldDelegate.scroll;
}
