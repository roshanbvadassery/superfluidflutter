import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// A damped spring solved exactly, so it is stable at any frame rate.
///
/// Changing [target] keeps the current [velocity], which lets a control
/// reverse direction mid-flight without a visible jump.
class LiquidSpring {
  /// Creates a spring at rest on [value].
  LiquidSpring(double value) : _x = value, target = value;

  double _x;

  /// Units per second.
  double velocity = 0;

  /// Where the spring settles.
  double target;

  /// The current position.
  double get value => _x;

  /// Whether the spring still needs frames.
  bool get active => _x != target || velocity != 0;

  /// Moves to [value] at once and stops.
  void jump(double value) {
    _x = value;
    target = value;
    velocity = 0;
  }

  /// Stops at the target.
  void finish() => jump(target);

  /// Advances by [seconds]. [response] is the undamped period in seconds and
  /// [damping] the damping ratio, where 1 settles without overshoot.
  void step(
    double seconds, {
    required double response,
    double damping = 0.8,
    double tolerance = 0.001,
  }) {
    if (!active || seconds <= 0 || !seconds.isFinite) return;
    if (response <= 0 || seconds > 2) {
      finish();
      return;
    }
    final omega = 2 * math.pi / response.clamp(0.04, 2.0);
    final decay = damping * omega;
    final frequency = math.sqrt(math.max(0, 1 - damping * damping)) * omega;
    final double scaled, cos;
    if (frequency == 0) {
      // sin(wt) / w approaches t at critical damping.
      scaled = seconds;
      cos = 1;
    } else {
      scaled = math.sin(frequency * seconds) / frequency;
      cos = math.cos(frequency * seconds);
    }
    final envelope = math.exp(-decay * seconds);
    final delta = _x - target;
    final v = velocity;
    _x = target + envelope * (delta * cos + (v + decay * delta) * scaled);
    velocity =
        envelope * (v * cos - (decay * v + omega * omega * delta) * scaled);
    if ((_x - target).abs() < tolerance && velocity.abs() < 10 * tolerance) {
      finish();
    }
  }
}

/// Which control a moving lens belongs to. Each has its own feel.
enum LensProfile {
  /// 37 by 24 switch thumb.
  toggle,

  /// Slider thumb.
  slider,

  /// Segmented control selection.
  segment,

  /// Dock selection.
  tab;

  /// The size of a resting [base] once raised by [lift].
  Size extent(Size base, double lift) {
    final Offset grow = switch (this) {
      toggle => Offset(
        base.width * (58 / 37 - 1),
        base.height * (38.333333 / 24 - 1),
      ),
      slider => Offset(base.width * 0.55, base.height * 0.55),
      segment => const Offset(24, 16),
      tab => const Offset(16, 16),
    };
    return Size(base.width + grow.dx * lift, base.height + grow.dy * lift);
  }

  void _lift(LiquidSpring spring, double dt, bool up) {
    switch (this) {
      case toggle || slider:
        spring.step(dt, response: up ? 0.27 : 0.50, damping: up ? 0.625 : 0.70);
      case segment || tab:
        spring.step(dt, response: 0.25, damping: 1);
    }
  }
}

/// Position and lift of a lens that rises under a finger and then settles.
class LensMotion extends ChangeNotifier {
  /// Creates a resting lens at [position], in logical pixels.
  LensMotion(TickerProvider vsync, this.profile, double position)
    : _center = LiquidSpring(position) {
    _ticker = vsync.createTicker(_tick);
  }

  /// The feel of this lens.
  final LensProfile profile;

  /// Skips straight to the end state when true.
  bool reduced = false;

  final LiquidSpring _center;
  final LiquidSpring _lift = LiquidSpring(0);
  late final Ticker _ticker;
  Duration? _last;
  bool _held = false;
  double _remaining = 0;

  /// The center of the lens on its track.
  double get position => _center.value;

  /// Where the lens is heading.
  double get target => _center.target;

  /// 0 at rest, 1 fully raised, briefly above 1 on overshoot.
  double get lift => _lift.value.clamp(0.0, 1.15);

  /// Whether a pointer holds the lens.
  bool get held => _held;

  /// Stretch along the direction of travel. Preserves area.
  double get stretch => 1 + 0.15 * _tanh(_center.velocity.abs() / 1100);

  static double _tanh(double x) {
    if (x > 20) return 1;
    final e = math.exp(2 * x);
    return (e - 1) / (e + 1);
  }

  /// Heads for [x]. While [held], the lens stays raised.
  void moveTo(double x, {required bool held}) {
    final resting = !_lift.active && _lift.value == 0;
    _center.target = x;
    if (reduced) {
      _held = held;
      _center.finish();
      _lift.jump(0);
      notifyListeners();
      return;
    }
    if (held) _lift.target = 1;
    if (held && !_held) {
      // A quick tap still shows the glass for a moment.
      _remaining = 0.22;
      if (resting) profile._lift(_lift, 1 / 120, true);
    }
    _held = held;
    if (!held && _remaining <= 0 && !_waiting) _lift.target = 0;
    _start();
  }

  /// Raises the lens for the length of one tap while it travels to [x].
  void tapTo(double x) {
    moveTo(_center.target, held: true);
    moveTo(x, held: false);
  }

  /// Moves without animating.
  void jumpTo(double x) {
    _center.jump(x);
    if (!_held) _lift.jump(0);
    notifyListeners();
  }

  bool get _waiting =>
      (profile == LensProfile.segment || profile == LensProfile.tab) &&
      (_center.target - _center.value).abs() > 8 &&
      _lift.target > 0;

  void _start() {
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
    advance(dt);
    notifyListeners();
    if (!_center.active && !_lift.active && _remaining <= 0) _ticker.stop();
  }

  /// Integrates [dt] seconds of motion.
  @visibleForTesting
  void advance(double dt) {
    if (dt <= 0) return;
    switch (profile) {
      case LensProfile.toggle:
        _center.step(dt, response: 0.30, damping: 0.75, tolerance: 0.022);
      case LensProfile.slider:
        _center.step(dt, response: 0.19869, damping: 1);
      case LensProfile.segment || LensProfile.tab:
        _center.step(
          dt,
          response: _held ? 0.20 : 0.40,
          damping: 0.85,
          tolerance: 0.05,
        );
    }
    final rise = math.min(dt, _remaining);
    _remaining -= rise;
    if (_held || _waiting) {
      profile._lift(_lift, dt, true);
    } else {
      profile._lift(_lift, rise, true);
      if (_remaining <= 0) {
        _lift.target = 0;
        profile._lift(_lift, dt - rise, false);
      }
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}
