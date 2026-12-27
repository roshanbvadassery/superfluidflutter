import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'host.dart';
import 'shaders.dart';
import 'spring.dart';
import 'theme.dart';

/// Shadow cast by a pane.
enum LiquidElevation {
  /// No shadow.
  none,

  /// A close shadow for buttons and bars.
  low,

  /// A wide shadow for menus, sheets and alerts.
  high,
}

/// A rounded surface that bends and diffuses the host's backdrop.
///
/// This is the building block of every control. Use [LiquidPane] for a padded
/// card. Without a [LiquidGlassHost] above, it paints a translucent fill.
class LiquidGlass extends StatefulWidget {
  /// Creates a glass surface.
  const LiquidGlass({
    super.key,
    this.child,
    this.radius = 24,
    this.material = LiquidMaterial.regular,
    this.tint,
    this.elevation = LiquidElevation.low,
    this.interactive = false,
    this.fill,
  }) : circles = 0;

  /// Merges two to five circles into one body, as drops of water do.
  ///
  /// The circles are as tall as the widget and spread evenly over its width.
  /// They fuse while closer than about a quarter of their size, and pinch
  /// apart beyond that.
  const LiquidGlass.fused({
    super.key,
    this.child,
    required this.circles,
    this.interactive = false,
  }) : assert(circles >= 2 && circles <= 5),
       radius = double.infinity,
       material = LiquidMaterial.clear,
       tint = null,
       elevation = LiquidElevation.none,
       fill = null;

  /// Number of merged circles, or 0 for a single pane.
  final int circles;

  /// Body color mixed over the scene, from 0 to 1, for text on busy
  /// backdrops. Defaults to what [material] needs.
  final double? fill;

  /// Content drawn above the glass, clipped to nothing.
  final Widget? child;

  /// Corner radius. Large values give a capsule.
  final double radius;

  /// How the backdrop is treated.
  final LiquidMaterial material;

  /// Colors the glass. The alpha channel sets the strength.
  final Color? tint;

  /// The shadow.
  final LiquidElevation elevation;

  /// Whether light gathers under a touching finger.
  final bool interactive;

  @override
  State<LiquidGlass> createState() => _LiquidGlassState();
}

class _LiquidGlassState extends State<LiquidGlass>
    with SingleTickerProviderStateMixin {
  _Contact? _contact;

  _Contact get _active => _contact ??= _Contact(this);

  @override
  void dispose() {
    _contact?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = LiquidTheme.of(context);
    final surface = ValueListenableBuilder(
      valueListenable: SuperfluidFlutter.ready,
      builder: (context, ready, child) => _GlassSurface(
        source: style.reducedTransparency || !ready
            ? null
            : BackdropScope.of(context),
        radius: widget.radius,
        material: widget.material,
        tint: widget.tint,
        elevation: widget.elevation,
        circles: widget.circles,
        fill: widget.fill,
        style: style,
        pixel: 1 / MediaQuery.devicePixelRatioOf(context),
        contact: widget.interactive ? _active : null,
        child: child,
      ),
      child: widget.child,
    );
    if (!widget.interactive || style.reducedMotion) return surface;
    return Listener(
      onPointerDown: (e) => _active.press(e.localPosition),
      onPointerMove: (e) => _active.move(e.localPosition),
      onPointerUp: (_) => _active.release(),
      onPointerCancel: (_) => _active.release(),
      child: surface,
    );
  }
}

/// A padded glass card.
class LiquidPane extends StatelessWidget {
  /// Creates a card.
  const LiquidPane({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.radius = 28,
    this.material = LiquidMaterial.regular,
    this.tint,
    this.elevation = LiquidElevation.low,
    this.fill,
  });

  /// Body color mixed over the scene. See [LiquidGlass.fill].
  final double? fill;

  /// The content.
  final Widget child;

  /// Space around the content.
  final EdgeInsetsGeometry padding;

  /// Corner radius.
  final double radius;

  /// How the backdrop is treated.
  final LiquidMaterial material;

  /// Colors the glass.
  final Color? tint;

  /// The shadow.
  final LiquidElevation elevation;

  @override
  Widget build(BuildContext context) => LiquidGlass(
    radius: radius,
    material: material,
    tint: tint,
    elevation: elevation,
    fill: fill,
    child: DefaultTextStyle.merge(
      style: LiquidTheme.of(context).text(16),
      child: Padding(padding: padding, child: child),
    ),
  );
}

/// The glow that follows a finger.
class _Contact extends ChangeNotifier {
  _Contact(TickerProvider vsync) {
    _ticker = vsync.createTicker(_tick);
  }

  late final Ticker _ticker;
  final LiquidSpring _light = LiquidSpring(0);
  Duration? _last;
  Offset at = Offset.zero;

  double get intensity => _light.value.clamp(0.0, 1.0);
  double get spread => _light.target == 0 ? 1 - intensity : 0;

  void press(Offset position) {
    at = position;
    _go(1);
  }

  void move(Offset position) {
    at = position;
    notifyListeners();
  }

  void release() => _go(0);

  void _go(double target) {
    _light.target = target;
    if (!_ticker.isActive) {
      _last = null;
      _ticker.start();
    }
  }

  void _tick(Duration now) {
    final dt = _last == null
        ? 1 / 120
        : (now - _last!).inMicroseconds / Duration.microsecondsPerSecond;
    _last = now;
    _light.step(dt, response: _light.target == 1 ? 0.18 : 0.45, damping: 1);
    notifyListeners();
    if (!_light.active) _ticker.stop();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}

class _GlassSurface extends SingleChildRenderObjectWidget {
  const _GlassSurface({
    required this.source,
    required this.radius,
    required this.material,
    required this.tint,
    required this.elevation,
    required this.circles,
    required this.fill,
    required this.style,
    required this.pixel,
    required this.contact,
    super.child,
  });

  final BackdropSource? source;
  final double radius;
  final LiquidMaterial material;
  final Color? tint;
  final LiquidElevation elevation;
  final int circles;
  final double? fill;
  final LiquidStyle style;
  final double pixel;
  final _Contact? contact;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderGlass(this);

  @override
  void updateRenderObject(BuildContext context, _RenderGlass renderObject) =>
      renderObject.config = this;
}

/// Paints a shader that samples a [BackdropSource] while the scene is built,
/// after the backdrop has been captured for the same frame.
abstract class _RenderSampler extends RenderProxyBox {
  final LayerHandle<_SampleLayer> _handle = LayerHandle();

  BackdropSource? get source;

  /// How far the drawing reaches beyond [size].
  double get bleed;

  void paintSample(Canvas canvas);

  void paintFallback(Canvas canvas);

  @override
  bool get alwaysNeedsCompositing => source != null;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (source == null) {
      _handle.layer = null;
      final canvas = context.canvas;
      canvas.save();
      canvas.translate(offset.dx, offset.dy);
      paintFallback(canvas);
      canvas.restore();
    } else {
      final layer = _handle.layer ??= _SampleLayer(this);
      layer
        ..offset = offset
        ..estimatedBounds = (offset & size).inflate(bleed);
      context.addLayer(layer);
    }
    super.paint(context, offset);
  }

  /// Sets the pane-to-host transform on [shader], starting at [index].
  int setTransform(ui.FragmentShader shader, int index) {
    final m = getTransformTo(source!.box).storage;
    final host = source!.size;
    var i = index;
    for (final v in [m[0], m[1], m[4], m[5], m[12], m[13]]) {
      shader.setFloat(i++, v);
    }
    shader.setFloat(i++, host.width);
    shader.setFloat(i++, host.height);
    return i;
  }

  @override
  void dispose() {
    _handle.layer = null;
    super.dispose();
  }
}

class _SampleLayer extends Layer {
  _SampleLayer(this.pane);

  final _RenderSampler pane;
  Offset offset = Offset.zero;
  Rect estimatedBounds = Rect.zero;

  // The backdrop can change, or the pane can scroll, without a repaint here.
  @override
  bool get alwaysNeedsAddToScene => true;

  @override
  Rect describeClipBounds() => estimatedBounds;

  @override
  bool findAnnotations<S extends Object>(
    AnnotationResult<S> result,
    Offset localPosition, {
    required bool onlyFirst,
  }) => false;

  @override
  void addToScene(ui.SceneBuilder builder) {
    if (!pane.attached) return;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    if (pane.source?.available ?? false) {
      pane.paintSample(canvas);
    } else {
      pane.paintFallback(canvas);
    }
    final picture = recorder.endRecording();
    builder.addPicture(offset, picture);
    picture.dispose();
  }
}

class _RenderGlass extends _RenderSampler {
  _RenderGlass(this._config);

  ui.FragmentShader? _shader;

  _GlassSurface _config;
  set config(_GlassSurface value) {
    final old = _config;
    _config = value;
    if (attached && old.contact != value.contact) {
      old.contact?.removeListener(markNeedsPaint);
      value.contact?.addListener(markNeedsPaint);
    }
    if ((old.source == null) != (value.source == null)) {
      markNeedsCompositingBitsUpdate();
    }
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _config.contact?.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _config.contact?.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  BackdropSource? get source => _config.source;

  @override
  double get bleed => switch (_config.elevation) {
    LiquidElevation.none => 1,
    LiquidElevation.low => 17,
    LiquidElevation.high => 57,
  };

  @override
  void paintSample(Canvas canvas) {
    final c = _config;
    final style = c.style;
    final material = c.material;
    final thin = c.tint != null;
    final image = source!.sample(
      (c.circles > 0
              ? 0.0
              : thin
              ? 3.5
              : material.diffusion) *
          style.data.diffusion,
    );
    if (image == null || size.isEmpty) return;
    final s = _shader ??= glassProgram!.fragmentShader();
    final tint = c.tint ?? const Color(0x00000000);
    final contact = c.contact;
    var i = 0;
    s.setFloat(i++, size.width);
    s.setFloat(i++, size.height);
    s.setFloat(i++, math.min(c.radius, size.shortestSide / 2));
    s.setFloat(i++, c.pixel);
    i = setTransform(s, i);
    for (final v in [
      tint.r,
      tint.g,
      tint.b,
      tint.a,
      style.dark ? 1.0 : 0.0,
      material == LiquidMaterial.clear || material == LiquidMaterial.clearLarge
          ? 1.0
          : 0.0,
      if (c.circles > 0)
        style.dark ? 0.47 : 0.37
      else
        c.fill ??
            (material == LiquidMaterial.panel && style.dark
                ? 0.79
                : material.veil),
      c.elevation.index.toDouble(),
      style.data.refraction,
      contact?.at.dx ?? 0,
      contact?.at.dy ?? 0,
      contact?.intensity ?? 0,
      contact?.spread ?? 0,
      material == LiquidMaterial.clearLarge ? 1.0 : 0.0,
      c.circles.toDouble(),
    ]) {
      s.setFloat(i++, v);
    }
    s.setImageSampler(0, image, filterQuality: FilterQuality.low);
    canvas.drawRect((Offset.zero & size).inflate(bleed), Paint()..shader = s);
  }

  @override
  void paintFallback(Canvas canvas) {
    final style = _config.style;
    final solid = style.reducedTransparency;
    final r = math.min(_config.radius, size.shortestSide / 2);
    final shape = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(r),
    );
    final tint = _config.tint;
    canvas.drawRRect(
      shape,
      Paint()
        ..color = tint != null
            ? (solid ? Color.alphaBlend(tint, style.body) : tint)
            : style.body.withValues(alpha: solid ? 1 : 0.78),
    );
    canvas.drawRRect(
      shape.deflate(0.35),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7
        ..color = style.ink.withValues(alpha: 0.13),
    );
  }

  @override
  void dispose() {
    _shader?.dispose();
    super.dispose();
  }
}

/// A round loupe that enlarges the host's backdrop.
///
/// It shows the point [focus] pixels away from its own center, so a loupe can
/// float above the finger while showing what is underneath.
class LiquidMagnifier extends StatelessWidget {
  /// Creates a loupe.
  const LiquidMagnifier({
    super.key,
    this.size = const Size(120, 80),
    this.zoom = 1.6,
    this.focus = Offset.zero,
  }) : assert(zoom >= 1);

  /// Size of the lens. Its ends are always round.
  final Size size;

  /// Magnification.
  final double zoom;

  /// Offset of the magnified point from the lens center.
  final Offset focus;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: SuperfluidFlutter.ready,
    builder: (context, ready, _) => SizedBox.fromSize(
      size: size,
      child: _Loupe(
        source: ready ? BackdropScope.of(context) : null,
        zoom: zoom,
        focus: focus,
        pixel: 1 / MediaQuery.devicePixelRatioOf(context),
      ),
    ),
  );
}

class _Loupe extends LeafRenderObjectWidget {
  const _Loupe({
    required this.source,
    required this.zoom,
    required this.focus,
    required this.pixel,
  });

  final BackdropSource? source;
  final double zoom;
  final Offset focus;
  final double pixel;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderLoupe(this);

  @override
  void updateRenderObject(BuildContext context, _RenderLoupe renderObject) =>
      renderObject.config = this;
}

class _RenderLoupe extends _RenderSampler {
  _RenderLoupe(this._config);

  ui.FragmentShader? _shader;

  _Loupe _config;
  set config(_Loupe value) {
    final old = _config;
    _config = value;
    if ((old.source == null) != (value.source == null)) {
      markNeedsCompositingBitsUpdate();
    }
    markNeedsPaint();
  }

  @override
  BackdropSource? get source => _config.source;

  @override
  double get bleed => 1;

  @override
  Size computeSizeForNoChild(BoxConstraints constraints) => constraints.biggest;

  @override
  void paintSample(Canvas canvas) {
    final image = source!.sample(0);
    if (image == null || size.isEmpty) return;
    final s = _shader ??= loupeProgram!.fragmentShader();
    s.setFloat(0, size.width);
    s.setFloat(1, size.height);
    s.setFloat(2, _config.pixel);
    s.setFloat(3, _config.zoom);
    final i = setTransform(s, 4);
    s.setFloat(i, _config.focus.dx);
    s.setFloat(i + 1, _config.focus.dy);
    s.setFloat(i + 2, size.shortestSide / 2);
    s.setImageSampler(0, image, filterQuality: FilterQuality.medium);
    canvas.drawRect((Offset.zero & size).inflate(1), Paint()..shader = s);
  }

  @override
  void paintFallback(Canvas canvas) {}

  @override
  void dispose() {
    _shader?.dispose();
    super.dispose();
  }
}

/// One drop in [LiquidDrops].
@immutable
class LiquidDrop {
  /// Creates a drop.
  const LiquidDrop(this.center, this.radius);

  /// Position within the widget.
  final Offset center;

  /// Size on its own. A radius of 0 hides the drop.
  final double radius;
}

/// Drops of thick glass that move freely and merge where they meet.
///
/// Fills its parent and ignores touches. Changes to [drops] repaint the glass
/// without a rebuild, so a ticker can drive it directly.
class LiquidDrops extends StatelessWidget {
  /// Creates a field of up to [maxDrops] drops.
  const LiquidDrops({
    super.key,
    required this.drops,
    this.tension = 14,
    this.glow,
  }) : assert(tension > 0);

  /// The most drops one field can hold.
  static const maxDrops = 8;

  /// The drops. Any beyond [maxDrops] are ignored.
  final ValueListenable<List<LiquidDrop>> drops;

  /// How far drops reach for each other. Higher makes thicker necks.
  final double tension;

  /// Color of the light that gathers opposite the highlight.
  final Color? glow;

  @override
  Widget build(BuildContext context) {
    final style = LiquidTheme.of(context);
    return IgnorePointer(
      child: ValueListenableBuilder(
        valueListenable: SuperfluidFlutter.ready,
        builder: (context, ready, _) => _Drops(
          source: ready && !style.reducedTransparency
              ? BackdropScope.of(context)
              : null,
          drops: drops,
          tension: tension,
          glow: glow,
          dark: style.dark,
          refraction: style.data.refraction,
          pixel: 1 / MediaQuery.devicePixelRatioOf(context),
        ),
      ),
    );
  }
}

class _Drops extends LeafRenderObjectWidget {
  const _Drops({
    required this.source,
    required this.drops,
    required this.tension,
    required this.glow,
    required this.dark,
    required this.refraction,
    required this.pixel,
  });

  final BackdropSource? source;
  final ValueListenable<List<LiquidDrop>> drops;
  final double tension;
  final Color? glow;
  final bool dark;
  final double refraction;
  final double pixel;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderDrops(this);

  @override
  void updateRenderObject(BuildContext context, _RenderDrops renderObject) =>
      renderObject.config = this;
}

class _RenderDrops extends _RenderSampler {
  _RenderDrops(this._config);

  ui.FragmentShader? _shader;

  _Drops _config;
  set config(_Drops value) {
    final old = _config;
    _config = value;
    if (attached && old.drops != value.drops) {
      old.drops.removeListener(markNeedsPaint);
      value.drops.addListener(markNeedsPaint);
    }
    if ((old.source == null) != (value.source == null)) {
      markNeedsCompositingBitsUpdate();
    }
    markNeedsPaint();
  }

  @override
  BackdropSource? get source => _config.source;

  @override
  double get bleed => 0;

  @override
  Size computeSizeForNoChild(BoxConstraints constraints) => constraints.biggest;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _config.drops.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _config.drops.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void paintSample(Canvas canvas) {
    final image = source!.sample(0);
    final program = dropsProgram;
    if (image == null || program == null || size.isEmpty) return;
    final c = _config;
    final drops = c.drops.value;
    var area = Rect.zero;
    final s = _shader ??= program.fragmentShader();
    s.setFloat(0, size.width);
    s.setFloat(1, size.height);
    s.setFloat(2, c.pixel);
    s.setFloat(3, c.tension);
    var i = setTransform(s, 4);
    final glow = c.glow;
    for (final v in [
      c.refraction,
      c.dark ? 1.0 : 0.0,
      glow?.r ?? 0,
      glow?.g ?? 0,
      glow?.b ?? 0,
      glow?.a ?? 0,
    ]) {
      s.setFloat(i++, v);
    }
    for (var n = 0; n < LiquidDrops.maxDrops; n++) {
      final drop = n < drops.length ? drops[n] : null;
      s.setFloat(i++, drop?.center.dx ?? 0);
      s.setFloat(i++, drop?.center.dy ?? 0);
      s.setFloat(i++, drop?.radius ?? 0);
      s.setFloat(i++, 0);
      if (drop == null || drop.radius <= 0.5) continue;
      final box = Rect.fromCircle(center: drop.center, radius: drop.radius);
      area = area.isEmpty ? box : area.expandToInclude(box);
    }
    // Only shade the pixels that the drops and their glow can reach.
    area = area.inflate(3 * c.tension + 90).intersect(Offset.zero & size);
    if (drops.isEmpty || area.isEmpty) return;
    s.setImageSampler(0, image, filterQuality: FilterQuality.low);
    canvas.drawRect(area, Paint()..shader = s);
  }

  @override
  void paintFallback(Canvas canvas) {
    var path = Path();
    for (final drop in _config.drops.value.take(LiquidDrops.maxDrops)) {
      path = Path.combine(
        PathOperation.union,
        path,
        Path()
          ..addOval(Rect.fromCircle(center: drop.center, radius: drop.radius)),
      );
    }
    final color = _config.dark
        ? const Color(0xff2c2c30)
        : const Color(0xfff4f4f7);
    canvas.drawPath(path, Paint()..color = color.withValues(alpha: 0.82));
  }

  @override
  void dispose() {
    _shader?.dispose();
    super.dispose();
  }
}

/// A raised lens over a [BackdropCapture] of the control below it.
class LensOverlay extends LeafRenderObjectWidget {
  /// Creates a lens that fills its parent.
  const LensOverlay({
    super.key,
    required this.source,
    required this.lift,
    required this.dark,
    required this.pixel,
    this.zoom = 1.16,
  });

  /// The picture of the control.
  final BackdropSource source;

  /// 0 lies flat, 1 is fully raised.
  final double lift;

  /// Whether glass is dark.
  final bool dark;

  /// Logical size of a device pixel.
  final double pixel;

  /// Magnification at full lift.
  final double zoom;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderLensOverlay(this);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderLensOverlay renderObject,
  ) => renderObject.config = this;
}

/// Draws a [LensOverlay].
class RenderLensOverlay extends _RenderSampler {
  /// Creates a lens.
  RenderLensOverlay(this._config);

  ui.FragmentShader? _shader;

  LensOverlay _config;

  /// The current settings.
  set config(LensOverlay value) {
    _config = value;
    markNeedsPaint();
  }

  @override
  BackdropSource? get source => _config.source;

  @override
  double get bleed => 17;

  @override
  bool hitTestSelf(Offset position) => false;

  @override
  Size computeSizeForNoChild(BoxConstraints constraints) => constraints.biggest;

  @override
  void paintSample(Canvas canvas) {
    final image = source!.sample(0);
    final program = lensProgram;
    if (image == null || program == null || size.isEmpty) return;
    final s = _shader ??= program.fragmentShader();
    final c = _config;
    final origin = MatrixUtils.transformPoint(
      getTransformTo(source!.box),
      Offset.zero,
    );
    var i = 0;
    for (final v in [
      0.0,
      0.0,
      size.width,
      size.height,
      -origin.dx,
      -origin.dy,
      source!.size.width,
      source!.size.height,
      c.pixel,
      c.lift,
      9 * c.lift,
      c.dark ? 1.0 : 0.0,
      0.0,
      1 + (c.zoom - 1) * c.lift,
    ]) {
      s.setFloat(i++, v);
    }
    s.setImageSampler(0, image, filterQuality: FilterQuality.low);
    canvas.drawRect((Offset.zero & size).inflate(bleed), Paint()..shader = s);
  }

  @override
  void paintFallback(Canvas canvas) {}

  @override
  void dispose() {
    _shader?.dispose();
    super.dispose();
  }
}

/// Paints a control's rail and the glass thumb that refracts it.
///
/// [rail] draws in the canvas space of [bounds]. A resting thumb is a plain
/// fill of [color], which fades away as the lens rises.
void paintLensThumb(
  Canvas canvas, {
  required Rect bounds,
  required Rect thumb,
  required double lift,
  required double pixel,
  required LensProfile profile,
  required bool dark,
  required bool solid,
  required Color color,
  required ui.FragmentShader? shader,
  required void Function(Canvas canvas) rail,
}) {
  final shape = RRect.fromRectAndRadius(
    thumb,
    Radius.circular(thumb.shortestSide / 2),
  );
  final rest = (1 - lift).clamp(0.0, 1.0);
  if (lift <= 0.005 || solid || shader == null) {
    rail(canvas);
    if (profile == LensProfile.slider || profile == LensProfile.toggle) {
      _thumbShadow(canvas, shape, 1);
    }
    canvas.drawRRect(shape, Paint()..color = color);
    return;
  }

  // Take a private picture of the rail for the lens to look through.
  final scale = 1 / pixel;
  final w = math.max(1, (bounds.width * scale).ceil());
  final h = math.max(1, (bounds.height * scale).ceil());
  final recorder = ui.PictureRecorder();
  final scratch = Canvas(recorder);
  scratch.scale(w / bounds.width, h / bounds.height);
  scratch.translate(-bounds.left, -bounds.top);
  rail(scratch);
  final picture = recorder.endRecording();
  final image = picture.toImageSync(w, h);
  picture.dispose();

  // Leave the area under the lens empty, or the rail would show twice.
  canvas.save();
  canvas.clipPath(
    Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(bounds.inflate(40))
      ..addRRect(shape),
  );
  rail(canvas);
  if (profile == LensProfile.slider) _thumbShadow(canvas, shape, rest);
  canvas.restore();

  final reach = switch (profile) {
    LensProfile.toggle => 50 - 41 * lift,
    LensProfile.slider => 0.0,
    LensProfile.segment || LensProfile.tab => 9 * lift,
  };
  final small = profile == LensProfile.toggle || profile == LensProfile.slider;
  var i = 0;
  for (final v in [
    thumb.left,
    thumb.top,
    thumb.width,
    thumb.height,
    bounds.left,
    bounds.top,
    bounds.width,
    bounds.height,
    pixel,
    lift,
    reach,
    dark ? 1.0 : 0.0,
    small ? 1.0 : 0.0,
    1.0,
  ]) {
    shader.setFloat(i++, v);
  }
  shader.setImageSampler(0, image, filterQuality: FilterQuality.low);
  canvas.drawRect(thumb.inflate(17), Paint()..shader = shader);
  canvas.drawRRect(
    shape,
    Paint()..color = color.withValues(alpha: color.a * rest),
  );
  // The recorded drawing keeps the pixels alive.
  SchedulerBinding.instance.addPostFrameCallback((_) => image.dispose());
}

void _thumbShadow(Canvas canvas, RRect shape, double amount) {
  if (amount <= 0) return;
  canvas.drawRRect(
    shape.shift(const Offset(0, 1)),
    Paint()
      ..color = Color.fromRGBO(0, 0, 0, 0.14 * amount)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.5),
  );
}
