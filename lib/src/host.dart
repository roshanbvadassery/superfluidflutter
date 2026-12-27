import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'shaders.dart';

/// Draws [backdrop] behind [child] and lets glass in [child] refract it.
///
/// The backdrop can be anything Flutter paints: an image, a scrolling list,
/// an animation, or another host with glass of its own. Glass inside [child]
/// updates in the same frame as the backdrop.
///
/// Glass never samples other glass in the same [child]. To put a dock above
/// a list of glass cards, nest hosts and make the inner one the backdrop of
/// the outer one.
///
/// Platform views such as maps and web views have their own compositor and
/// appear as holes in the glass.
class LiquidGlassHost extends StatefulWidget {
  /// Creates a host that fills its parent.
  const LiquidGlassHost({
    super.key,
    required this.backdrop,
    required this.child,
    this.resolution = 1,
  }) : assert(resolution > 0 && resolution <= 1);

  /// What the glass refracts.
  final Widget backdrop;

  /// Controls drawn above the backdrop.
  final Widget child;

  /// Backdrop capture size relative to the screen. Lower it to save memory
  /// when all glass is frosted and the loss of detail cannot be seen.
  final double resolution;

  @override
  State<LiquidGlassHost> createState() => _LiquidGlassHostState();
}

class _LiquidGlassHostState extends State<LiquidGlassHost> {
  final BackdropSource _source = BackdropSource();

  @override
  void initState() {
    super.initState();
    SuperfluidFlutter.ensureInitialized();
  }

  @override
  void dispose() {
    _source.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _source.pixelRatio =
        (MediaQuery.maybeDevicePixelRatioOf(context) ??
            View.of(context).devicePixelRatio) *
        widget.resolution;
    return PageScope(
      source: PageScope.of(context) ?? _source,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Painted first, so every pane above finds this frame's capture.
          BackdropCapture(source: _source, child: widget.backdrop),
          BackdropScope(source: _source, child: widget.child),
        ],
      ),
    );
  }
}

/// A [LiquidGlassHost] over one image, cropped to cover.
class LiquidWallpaperHost extends StatelessWidget {
  /// Creates a wallpaper host.
  const LiquidWallpaperHost({
    super.key,
    required this.image,
    required this.child,
    this.alignment = Alignment.center,
  });

  /// The wallpaper.
  final ImageProvider image;

  /// Controls drawn above the wallpaper.
  final Widget child;

  /// Which part of the image survives cropping.
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => LiquidGlassHost(
    backdrop: Image(
      image: image,
      fit: BoxFit.cover,
      alignment: alignment,
      gaplessPlayback: true,
      excludeFromSemantics: true,
    ),
    child: child,
  );
}

/// Hands the nearest [BackdropSource] to glass.
class BackdropScope extends InheritedTheme {
  /// Creates a scope.
  const BackdropScope({super.key, required this.source, required super.child});

  /// The capture to sample. Null falls back to a plain fill.
  final BackdropSource? source;

  /// The nearest capture, if any.
  static BackdropSource? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<BackdropScope>()?.source;

  // Lets sheets, menus and alerts sample the page they came from.
  @override
  Widget wrap(BuildContext context, Widget child) =>
      BackdropScope(source: source, child: child);

  @override
  bool updateShouldNotify(BackdropScope oldWidget) =>
      source != oldWidget.source;
}

/// The outermost host of a page. Sheets, menus and alerts float above all of
/// it, so they sample this one even when opened from a nested host.
class PageScope extends InheritedWidget {
  /// Creates a scope.
  const PageScope({super.key, required this.source, required super.child});

  /// The capture that covers the most of the page.
  final BackdropSource source;

  /// The outermost capture, if any.
  static BackdropSource? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PageScope>()?.source;

  /// The outermost capture, without rebuilding on changes.
  static BackdropSource? read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<PageScope>()?.source;

  @override
  bool updateShouldNotify(PageScope oldWidget) => source != oldWidget.source;
}

/// The latest picture of a host's backdrop, with blurred copies made on
/// demand and shared by every pane that wants the same blur.
class BackdropSource {
  /// Pixels per logical pixel in the capture.
  double pixelRatio = 1;

  /// The render object that owns the capture's coordinate space.
  RenderBox? box;

  /// Logical size of the capture.
  Size size = Size.zero;

  ui.Image? _sharp;
  final Map<int, ui.Image> _blurred = {};

  /// Whether there is something to sample.
  bool get available => _sharp != null && (box?.attached ?? false);

  void _replace(ui.Image image, Size logical) {
    _release();
    _sharp = image;
    size = logical;
  }

  void _release() {
    final old = [?_sharp, ..._blurred.values];
    _sharp = null;
    _blurred.clear();
    if (old.isEmpty) return;
    // Layers from the frame on screen can still refer to these.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      for (final image in old) {
        image.dispose();
      }
    }, debugLabel: 'BackdropSource.release');
  }

  /// The capture diffused by [sigma] logical pixels.
  ui.Image? sample(double sigma) {
    final sharp = _sharp;
    if (sharp == null) return null;
    if (sigma < 0.25) return sharp;
    return _blurred.putIfAbsent((sigma * 8).round(), () {
      final physical = sigma * pixelRatio;
      // Blur hides fine detail, so a smaller grid looks the same.
      final shrink = physical >= 12
          ? 4.0
          : physical >= 5
          ? 2.0
          : 1.0;
      final w = math.max(1, (sharp.width / shrink).ceil());
      final h = math.max(1, (sharp.height / shrink).ceil());
      final target = Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble());
      final recorder = ui.PictureRecorder();
      final s = physical / shrink;
      Canvas(recorder, target).drawImageRect(
        sharp,
        Rect.fromLTWH(0, 0, sharp.width.toDouble(), sharp.height.toDouble()),
        target,
        Paint()
          ..filterQuality = FilterQuality.medium
          ..imageFilter = ui.ImageFilter.blur(
            sigmaX: s,
            sigmaY: s,
            tileMode: TileMode.clamp,
          ),
      );
      final picture = recorder.endRecording();
      final image = picture.toImageSync(w, h);
      picture.dispose();
      return image;
    });
  }

  /// Frees the images.
  void dispose() => _release();
}

/// Keeps a picture of [child] in [source] for glass to sample.
class BackdropCapture extends SingleChildRenderObjectWidget {
  /// Creates a capture.
  const BackdropCapture({
    super.key,
    required this.source,
    this.enabled = true,
    required Widget super.child,
  });

  /// Receives the pictures.
  final BackdropSource source;

  /// Whether anything is looking. Nothing is recorded otherwise.
  final bool enabled;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderBackdropCapture(source, source.pixelRatio, enabled);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderBackdropCapture renderObject,
  ) => renderObject
    ..pixelRatio = source.pixelRatio
    ..enabled = enabled;
}

/// Records the picture of a [BackdropCapture].
class RenderBackdropCapture extends RenderProxyBox {
  /// Creates a recorder.
  RenderBackdropCapture(this.source, this._pixelRatio, this._enabled);

  /// Receives the pictures.
  final BackdropSource source;

  double _pixelRatio;

  /// Pixels per logical pixel.
  set pixelRatio(double value) {
    if (value == _pixelRatio) return;
    _pixelRatio = value;
    markNeedsPaint();
  }

  bool _enabled;

  /// Whether to record.
  set enabled(bool value) {
    if (value == _enabled) return;
    _enabled = value;
    markNeedsPaint();
  }

  @override
  bool get isRepaintBoundary => true;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    source.box = this;
  }

  @override
  void detach() {
    if (identical(source.box, this)) source.box = null;
    super.detach();
  }

  @override
  OffsetLayer updateCompositedLayer({
    required covariant CaptureLayer? oldLayer,
  }) => (oldLayer ?? CaptureLayer(source))
    ..enabled = _enabled
    ..bounds = Offset.zero & size;
}

/// Takes a picture of its children whenever they change.
///
/// The framework calls [addToScene] only if something in the subtree changed.
/// Otherwise it reuses the engine layer, and the last picture stays valid.
class CaptureLayer extends OffsetLayer {
  /// Creates a layer.
  CaptureLayer(this.source);

  /// Receives the pictures.
  final BackdropSource source;

  bool _enabled = true;

  /// Whether to record.
  set enabled(bool value) {
    if (value == _enabled) return;
    _enabled = value;
    if (!value) source._release();
    markNeedsAddToScene();
  }

  Rect _bounds = Rect.zero;

  /// The recorded area.
  set bounds(Rect value) {
    if (value == _bounds) return;
    _bounds = value;
    markNeedsAddToScene();
  }

  @override
  void addToScene(ui.SceneBuilder builder) {
    final ratio = source.pixelRatio;
    if (_bounds.isEmpty || !_enabled) {
      super.addToScene(builder);
      return;
    }
    final w = (_bounds.width * ratio).ceil();
    final h = (_bounds.height * ratio).ceil();
    final scratch = ui.SceneBuilder();
    scratch.pushTransform(
      Matrix4.diagonal3Values(w / _bounds.width, h / _bounds.height, 1).storage,
    );
    addChildrenToScene(scratch);
    scratch.pop();
    final scene = scratch.build();
    source._replace(scene.toImageSync(w, h), _bounds.size);
    scene.dispose();
    super.addToScene(builder);
  }
}
