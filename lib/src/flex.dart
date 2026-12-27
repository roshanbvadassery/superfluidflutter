import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'spring.dart';
import 'theme.dart';

/// Makes [child] behave like a drop of liquid under a finger.
///
/// It swells the moment it is touched, leans and stretches toward the finger,
/// then wobbles back into shape. Taps and drags still reach [child].
class LiquidFlex extends StatefulWidget {
  /// Creates a flexible area.
  const LiquidFlex({
    super.key,
    required this.child,
    this.enabled = true,
    this.travel = 9,
  });

  /// What deforms.
  final Widget child;

  /// Whether touches have an effect.
  final bool enabled;

  /// How far the shape can be pulled away, in logical pixels.
  final double travel;

  @override
  State<LiquidFlex> createState() => _LiquidFlexState();
}

class _LiquidFlexState extends State<LiquidFlex>
    with SingleTickerProviderStateMixin {
  late final _FlexMotion _motion = _FlexMotion(this);
  ScrollPosition? _scroll;
  int? _pointer;
  Offset _origin = Offset.zero;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scroll = Scrollable.maybeOf(context)?.position;
  }

  @override
  void didUpdateWidget(LiquidFlex oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled) _release();
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  void _release() {
    if (_pointer == null) return;
    _pointer = null;
    _motion.release();
  }

  @override
  Widget build(BuildContext context) {
    final still = !widget.enabled || LiquidTheme.of(context).reducedMotion;
    return Listener(
      onPointerDown: still
          ? null
          : (e) {
              if (_pointer != null) return;
              _pointer = e.pointer;
              _origin = e.position;
              _motion.pull(Offset.zero);
            },
      onPointerMove: still
          ? null
          : (e) {
              if (e.pointer != _pointer) return;
              // The list is moving, so the finger is no longer on the glass.
              if (_scroll?.isScrollingNotifier.value ?? false) {
                _release();
              } else {
                _motion.pull(e.position - _origin);
              }
            },
      onPointerUp: (e) => e.pointer == _pointer ? _release() : null,
      onPointerCancel: (e) => e.pointer == _pointer ? _release() : null,
      child: _Flex(motion: _motion, travel: widget.travel, child: widget.child),
    );
  }
}

class _FlexMotion extends ChangeNotifier {
  _FlexMotion(TickerProvider vsync) {
    _ticker = vsync.createTicker(_tick);
  }

  late final Ticker _ticker;
  final LiquidSpring _press = LiquidSpring(0);
  final LiquidSpring _x = LiquidSpring(0);
  final LiquidSpring _y = LiquidSpring(0);
  Duration? _last;
  bool _held = false;

  bool get resting => _press.value == 0 && _x.value == 0 && _y.value == 0;

  double get press => _press.value;

  Offset get offset => Offset(_x.value, _y.value);

  void pull(Offset delta) {
    _held = true;
    _press.target = 1;
    _x.target = delta.dx;
    _y.target = delta.dy;
    _start();
  }

  void release() {
    _held = false;
    _press.target = 0;
    _x.target = 0;
    _y.target = 0;
    _start();
  }

  void _start() {
    if (_ticker.isActive) return;
    _last = null;
    _ticker.start();
  }

  void _tick(Duration now) {
    // Lead the first frame, so a touch shows at once.
    final dt = _last == null
        ? 1 / 60
        : (now - _last!).inMicroseconds / Duration.microsecondsPerSecond;
    _last = now;
    if (_held) {
      _press.step(dt, response: 0.24, damping: 0.62);
      _x.step(dt, response: 0.16, damping: 0.86, tolerance: 0.02);
      _y.step(dt, response: 0.16, damping: 0.86, tolerance: 0.02);
    } else {
      _press.step(dt, response: 0.42, damping: 0.42);
      _x.step(dt, response: 0.40, damping: 0.40, tolerance: 0.02);
      _y.step(dt, response: 0.40, damping: 0.40, tolerance: 0.02);
    }
    notifyListeners();
    if (!_press.active && !_x.active && !_y.active) _ticker.stop();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}

class _Flex extends SingleChildRenderObjectWidget {
  const _Flex({
    required this.motion,
    required this.travel,
    required Widget super.child,
  });

  final _FlexMotion motion;
  final double travel;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderFlex(motion, travel);

  @override
  void updateRenderObject(BuildContext context, _RenderFlex renderObject) =>
      renderObject.travel = travel;
}

class _RenderFlex extends RenderProxyBox {
  _RenderFlex(this.motion, this._travel);

  final _FlexMotion motion;

  double _travel;
  set travel(double value) {
    if (value == _travel) return;
    _travel = value;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    motion.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    motion.removeListener(markNeedsPaint);
    super.detach();
  }

  static double _tanh(double x) {
    final e = math.exp(2 * math.min(x, 20));
    return (e - 1) / (e + 1);
  }

  Matrix4 get _transform {
    // Budgets are in pixels, so a wide card does not run into its neighbors.
    final w = math.max(1.0, size.width);
    final h = math.max(1.0, size.height);
    final lift = (13.5 / w).clamp(0.028, 0.108) * motion.press;
    final pull = motion.offset;
    final length = pull.distance;
    var shift = Offset.zero;
    var stretchX = 0.0;
    var stretchY = 0.0;
    if (length > 0) {
      final direction = pull / length;
      final amount = _tanh(length / 90);
      shift = direction * (_travel * _tanh(length / (_travel * 9)));
      final x = math.min(0.17, 15 / w) * amount * direction.dx * direction.dx;
      final y = math.min(0.17, 15 / h) * amount * direction.dy * direction.dy;
      // Volume is kept: what grows one way thins the other.
      stretchX = x - 0.55 * math.min(y, 15 / w);
      stretchY =
          y -
          0.55 *
              math.min(math.min(0.17, 15 / h) * amount, 0.12) *
              direction.dx *
              direction.dx;
    }
    final center = size.center(Offset.zero);
    return Matrix4.translationValues(
        center.dx + shift.dx,
        center.dy + shift.dy,
        0,
      )
      ..scaleByDouble(1 + lift + stretchX, 1 + lift * 0.85 + stretchY, 1, 1)
      ..translateByDouble(-center.dx, -center.dy, 0, 1);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.multiply(_transform);

  @override
  void paint(PaintingContext context, Offset offset) {
    if (motion.resting) {
      layer = null;
      super.paint(context, offset);
    } else {
      layer = context.pushTransform(
        needsCompositing,
        offset,
        _transform,
        super.paint,
        oldLayer: layer as TransformLayer?,
      );
    }
  }
}

/// The path of an underdamped spring, for route and layout transitions.
class LiquidCurve extends Curve {
  /// Creates a curve. Lower [damping] wobbles more.
  const LiquidCurve({this.damping = 0.6, this.cycles = 1.6});

  /// Damping ratio, between 0 and 1.
  final double damping;

  /// Undamped oscillations over the length of the curve.
  final double cycles;

  @override
  double transformInternal(double t) {
    final omega = 2 * math.pi * cycles;
    final f = omega * math.sqrt(1 - damping * damping);
    final decay = damping * omega;
    double rest(double t) =>
        math.exp(-decay * t) * (math.cos(f * t) + decay / f * math.sin(f * t));
    // Remove the residue at the end, so the curve lands on 1 exactly.
    return 1 - rest(t) + rest(1) * t;
  }
}
