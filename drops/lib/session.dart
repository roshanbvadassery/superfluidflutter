import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:superfluidflutter/superfluidflutter.dart';

/// Three colors that fill the digits from top to bottom.
enum Mood {
  ember([Color(0xffffc36a), Color(0xffff4d6a), Color(0xff8f43ff)]),
  lagoon([Color(0xff8dffd2), Color(0xff1fb6ff), Color(0xff4b4dff)]),
  meadow([Color(0xfff2ff7a), Color(0xff2fe39a), Color(0xff0a86d8)]),
  moon([Color(0xffffffff), Color(0xffc3c8da), Color(0xff747b96)]);

  const Mood(this.colors);

  final List<Color> colors;
}

/// The countdown. It reads the clock, so it stays right in the background.
class Session extends ChangeNotifier {
  Session({DateTime Function()? now}) : _now = now ?? DateTime.now;

  final DateTime Function() _now;

  int _minutes = 25;
  Duration _banked = Duration.zero;
  DateTime? _since;
  Mood _mood = Mood.ember;

  int get minutes => _minutes;
  Mood get mood => _mood;
  bool get running => _since != null;
  Duration get length => Duration(minutes: _minutes);

  Duration get elapsed {
    final since = _since;
    final total = since == null ? _banked : _banked + _now().difference(since);
    return total > length ? length : total;
  }

  bool get fresh => elapsed == Duration.zero;
  bool get finished => elapsed >= length;

  double get progress => elapsed.inMicroseconds / length.inMicroseconds;

  /// Whole seconds left, rounded up as people expect from a countdown.
  int get secondsLeft => ((length - elapsed).inMilliseconds / 1000).ceil();

  void choose(int minutes) {
    _minutes = minutes;
    reset();
  }

  void toggle() {
    if (running) {
      _banked = elapsed;
      _since = null;
    } else {
      if (finished) _banked = Duration.zero;
      _since = _now();
    }
    notifyListeners();
  }

  void reset() {
    _banked = Duration.zero;
    _since = null;
    notifyListeners();
  }

  /// Stops at zero. The digits stay there until the next start.
  void complete() {
    _banked = length;
    _since = null;
    notifyListeners();
  }

  void nextMood() {
    _mood = Mood.values[(_mood.index + 1) % Mood.values.length];
    notifyListeners();
  }
}

class _Body {
  _Body(this.size);

  final double size;
  Offset at = Offset.zero;
  Offset velocity = Offset.zero;
  Offset? finger;
  Offset grip = Offset.zero;

  /// A damped spring toward [home]. Small steps keep it stable.
  void pull(Offset home, double speed, double damping, double dt) {
    final force =
        (home - at) * (speed * speed) - velocity * (2 * damping * speed);
    velocity += force * dt;
    at += velocity * dt;
  }
}

/// The physics. One big drop carries five small ones, and a soft tail that
/// makes it stretch when it moves.
///
/// Each small drop is a fifth of the session. They leave when the timer
/// starts, and sink back one by one as time passes.
class DropField extends ChangeNotifier
    implements ValueListenable<List<LiquidDrop>> {
  static const small = 5;

  final _Body _main = _Body(1);
  final _Body _tail = _Body(0.8);
  final List<_Body> _small = [
    for (final size in [0.42, 0.30, 0.37, 0.25, 0.33]) _Body(size),
  ];
  final Map<int, _Body> _held = {};

  Rect _area = Rect.zero;
  double _time = 0;
  double _grow = 0;
  List<LiquidDrop> _value = const [];

  @override
  List<LiquidDrop> get value => _value;

  double get time => _time;

  double get _radius => math.min(_area.width, _area.height * 0.7) * 0.225;

  set area(Rect value) {
    if (value == _area) return;
    final first = _area.isEmpty;
    _area = value;
    if (first) {
      for (final body in [_main, _tail, ..._small]) {
        body.at = value.center;
      }
    }
  }

  /// How many small drops have returned at this point of a session.
  static int returned(double progress) =>
      (progress * small + 1e-9).floor().clamp(0, small);

  void grab(int pointer, Offset at) {
    // Small drops first, since the big one is easy to hit.
    _Body? best;
    var gap = 22.0;
    for (final body in _small) {
      final d = (body.at - at).distance - body.size * _radius;
      final free = (body.at - _main.at).distance > _radius;
      if (free && d < gap) {
        gap = d;
        best = body;
      }
    }
    final body = best ?? _main;
    if (_held.containsValue(body)) return;
    // Touching empty space calls the big drop over.
    final near = (body.at - at).distance < body.size * _radius + 22;
    body.grip = near ? body.at - at : Offset.zero;
    body.finger = at;
    _held[pointer] = body;
  }

  void drag(int pointer, Offset at) => _held[pointer]?.finger = at;

  void release(int pointer) => _held.remove(pointer)?.finger = null;

  /// Flings the small drops outward.
  void burst(double speed) {
    for (final (i, body) in _small.indexed) {
      final angle = i * 2 * math.pi / small + _time * 0.5;
      body.velocity += Offset.fromDirection(angle, speed);
    }
  }

  void step(
    double seconds, {
    required bool running,
    required double progress,
    bool still = false,
  }) {
    if (_area.isEmpty) return;
    var left = math.min(seconds, 0.1);
    while (left > 0) {
      final dt = math.min(left, 1 / 120);
      left -= dt;
      if (!still) _time += dt;
      _advance(dt, running, progress);
    }
    final r = _radius * (0.92 + 0.045 * _grow);
    _value = [
      LiquidDrop(_main.at, r),
      LiquidDrop(_tail.at, r * _tail.size),
      for (final body in _small) LiquidDrop(body.at, _radius * body.size),
    ];
    notifyListeners();
  }

  void _advance(double dt, bool running, double progress) {
    final t = _time;
    final r = _radius;
    final back = running ? returned(progress) : small;
    _grow += (back - _grow) * (1 - math.exp(-3 * dt));

    final roam = Offset(
      _area.width * (0.15 * math.sin(t * 0.43) + 0.05 * math.sin(t * 0.97)),
      _area.height * (0.17 * math.sin(t * 0.31 + 0.6) + 0.03 * math.cos(t)),
    );
    _move(_main, _area.center + roam, 3.4, 0.42, dt);
    _tail.pull(_main.at, 9, 0.38, dt);
    // A hard throw stretches the drop but never tears it in two.
    final lag = _tail.at - _main.at;
    if (lag.distance > r * 0.95) {
      _tail.at = _main.at + lag / lag.distance * (r * 0.95);
      _tail.velocity = _main.velocity;
    }

    for (final (i, body) in _small.indexed) {
      final out = running && i >= back;
      final turn = i * 2 * math.pi / small + t * (0.46 + 0.05 * (i % 3));
      // Out drops swing near enough to touch, cling and let go again.
      final reach = out
          ? r * (1.52 + 0.24 * math.sin(t * (0.7 + 0.13 * i) + i * 1.7))
          : r * (0.70 + 0.07 * math.sin(t * 1.1 + i * 2.1));
      _move(
        body,
        _main.at + Offset.fromDirection(turn, reach),
        out ? 4.6 : 6.5,
        out ? 0.38 : 0.52,
        dt,
      );
    }
  }

  void _move(_Body body, Offset home, double speed, double damping, double dt) {
    final finger = body.finger;
    if (finger == null) {
      body.pull(home, speed, damping, dt);
    } else {
      body.grip *= math.exp(-3 * dt);
      body.pull(finger + body.grip, 20, 0.72, dt);
    }
  }
}
