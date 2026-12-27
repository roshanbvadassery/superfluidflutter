import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Icons;

import 'buttons.dart';
import 'glass.dart';
import 'shaders.dart';
import 'spring.dart';
import 'theme.dart';

/// Shared state for controls with a moving lens.
mixin _LensState<T extends StatefulWidget>
    on State<T>, TickerProviderStateMixin<T> {
  late final LensMotion motion = LensMotion(this, profile, initialPosition);
  ui.FragmentShader? _shader;
  bool focused = false;

  LensProfile get profile;
  double get initialPosition;

  ui.FragmentShader? get shader => _shader ??= lensProgram?.fragmentShader();

  @override
  void initState() {
    super.initState();
    SuperfluidFlutter.ensureInitialized();
    motion;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    motion.reduced = LiquidTheme.of(context).reducedMotion;
  }

  @override
  void dispose() {
    motion.dispose();
    _shader?.dispose();
    super.dispose();
  }

  double get pixel => 1 / MediaQuery.devicePixelRatioOf(context);
}

typedef _Paint = void Function(Canvas canvas, Size size);

class _LensPainter extends CustomPainter {
  _LensPainter(Listenable motion, this.onPaint) : super(repaint: motion);

  final _Paint onPaint;

  @override
  void paint(Canvas canvas, Size size) => onPaint(canvas, size);

  @override
  bool shouldRepaint(_LensPainter oldDelegate) => true;
}

/// A switch whose thumb turns into a lens while it moves.
///
/// Tap it or drag the thumb. A drag commits when the finger lifts.
class LiquidSwitch extends StatefulWidget {
  /// Creates a switch. A null [onChanged] disables it.
  const LiquidSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.semanticLabel,
    this.activeColor,
  });

  /// Whether the switch is on.
  final bool value;

  /// Called with the new value.
  final ValueChanged<bool>? onChanged;

  /// The accessible name.
  final String? semanticLabel;

  /// Track color when on. Defaults to green.
  final Color? activeColor;

  @override
  State<LiquidSwitch> createState() => _LiquidSwitchState();
}

class _LiquidSwitchState extends State<LiquidSwitch>
    with TickerProviderStateMixin, _LensState {
  static const _travel = 22.0;
  double _drag = 0;

  @override
  LensProfile get profile => LensProfile.toggle;

  @override
  double get initialPosition => widget.value ? _travel : 0;

  @override
  void didUpdateWidget(LiquidSwitch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!motion.held && motion.target != initialPosition) {
      motion.tapTo(initialPosition);
    }
  }

  void _toggle() {
    motion.tapTo(widget.value ? 0 : _travel);
    LiquidTheme.of(context).actionFeedback();
    widget.onChanged!(!widget.value);
    _settle();
  }

  // The owner may reject the change, so follow whatever value it kept.
  void _settle() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted && !motion.held && motion.target != initialPosition) {
      motion.moveTo(initialPosition, held: false);
    }
  });

  void _finish({required bool cancelled}) {
    final next = cancelled ? widget.value : _drag >= _travel / 2;
    motion.moveTo(next ? _travel : 0, held: false);
    if (next != widget.value) {
      LiquidTheme.of(context).actionFeedback();
      widget.onChanged!(next);
    }
    _settle();
  }

  @override
  Widget build(BuildContext context) {
    final style = LiquidTheme.of(context);
    final enabled = widget.onChanged != null;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final sign = rtl ? -1.0 : 1.0;
    final on =
        widget.activeColor ??
        (style.dark ? const Color(0xff30d158) : const Color(0xff34c759));
    final off = style.dark ? const Color(0xff59595e) : const Color(0xffc5c5c7);

    void paint(Canvas canvas, Size size) {
      final track = Rect.fromCenter(
        center: size.center(Offset.zero),
        width: 63,
        height: 28,
      );
      final x = rtl ? _travel - motion.position : motion.position;
      final t = (motion.position / _travel).clamp(0.0, 1.0);
      paintLensThumb(
        canvas,
        bounds: track.inflate(14),
        thumb: Rect.fromCenter(
          center: Offset(track.left + 20.5 + x, track.center.dy),
          width: profile.extent(const Size(37, 24), motion.lift).width,
          height: profile.extent(const Size(37, 24), motion.lift).height,
        ),
        lift: motion.lift,
        pixel: pixel,
        profile: profile,
        dark: style.dark,
        solid: style.reducedTransparency,
        color: const Color(0xffffffff),
        shader: shader,
        rail: (canvas) => canvas.drawRRect(
          RRect.fromRectAndRadius(track, const Radius.circular(14)),
          Paint()..color = Color.lerp(off, on, t)!,
        ),
      );
    }

    return Semantics(
      container: true,
      toggled: widget.value,
      enabled: enabled,
      label: widget.semanticLabel,
      onTap: enabled ? _toggle : null,
      child: FocusableActionDetector(
        enabled: enabled,
        mouseCursor: enabled
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        onShowFocusHighlight: (v) => setState(() => focused = v),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              _toggle();
              return null;
            },
          ),
        },
        child: GestureDetector(
          excludeFromSemantics: true,
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? _toggle : null,
          onHorizontalDragStart: enabled
              ? (_) {
                  _drag = initialPosition;
                  motion.moveTo(_drag, held: true);
                }
              : null,
          onHorizontalDragUpdate: enabled
              ? (d) {
                  _drag += d.delta.dx * sign;
                  motion.moveTo(_drag.clamp(0, _travel), held: true);
                }
              : null,
          onHorizontalDragEnd: enabled
              ? (_) => _finish(cancelled: false)
              : null,
          onHorizontalDragCancel: enabled
              ? () {
                  if (motion.held) _finish(cancelled: true);
                }
              : null,
          child: Opacity(
            opacity: enabled ? 1 : 0.45,
            child: FocusRing(
              visible: focused,
              color: style.accent,
              child: CustomPaint(
                size: const Size(63, 48),
                painter: _LensPainter(motion, paint),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A slider with a glass thumb that magnifies its track.
class LiquidSlider extends StatefulWidget {
  /// Creates a slider. A null [onChanged] disables it.
  const LiquidSlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.onChangeEnd,
    this.min = 0,
    this.max = 1,
    this.divisions,
    this.semanticLabel,
    this.semanticValue,
  }) : assert(min < max),
       assert(divisions == null || divisions > 0);

  /// The current value.
  final double value;

  /// Called while dragging.
  final ValueChanged<double>? onChanged;

  /// Called once when the finger lifts.
  final ValueChanged<double>? onChangeEnd;

  /// The lowest value.
  final double min;

  /// The highest value.
  final double max;

  /// Number of equal steps. Null is continuous.
  final int? divisions;

  /// The accessible name.
  final String? semanticLabel;

  /// Formats the value for screen readers. Defaults to a percentage.
  final String Function(double value)? semanticValue;

  @override
  State<LiquidSlider> createState() => _LiquidSliderState();
}

class _LiquidSliderState extends State<LiquidSlider>
    with TickerProviderStateMixin, _LensState {
  static const _knob = 37.0;
  double _width = 0;
  double _last = 0;

  @override
  LensProfile get profile => LensProfile.slider;

  // Motion runs in pixels, which are known only after layout.
  @override
  double get initialPosition => 0;

  double get _travel => math.max(1, _width - _knob);

  double get _fraction =>
      ((widget.value - widget.min) / (widget.max - widget.min)).clamp(0, 1);

  @override
  void didUpdateWidget(LiquidSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!motion.held && _width > 0) {
      motion.moveTo(_fraction * _travel, held: false);
    }
  }

  double _snap(double t) {
    final n = widget.divisions;
    return n == null ? t : (t * n).round() / n;
  }

  double _value(double t) => widget.min + t * (widget.max - widget.min);

  void _to(double dx, bool rtl) {
    var t = ((dx - _knob / 2) / _travel).clamp(0.0, 1.0);
    if (rtl) t = 1 - t;
    t = _snap(t);
    motion.moveTo(t * _travel, held: true);
    final next = _value(t);
    if (next == _last) return;
    if (widget.divisions != null || t == 0 || t == 1) {
      LiquidTheme.of(context).selectionFeedback();
    }
    _last = next;
    widget.onChanged!(next);
  }

  void _nudge(int direction) {
    final step = 1 / (widget.divisions ?? 20);
    final next = _value((_fraction + step * direction).clamp(0, 1));
    if (next == widget.value) return;
    widget.onChanged!(next);
    widget.onChangeEnd?.call(next);
  }

  void _end() {
    if (!motion.held) return;
    motion.moveTo(motion.target, held: false);
    widget.onChangeEnd?.call(_last);
  }

  String _describe(double value) =>
      widget.semanticValue?.call(value) ??
      '${((value - widget.min) / (widget.max - widget.min) * 100).round()}%';

  @override
  Widget build(BuildContext context) {
    final style = LiquidTheme.of(context);
    final enabled = widget.onChanged != null;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final step = 1 / (widget.divisions ?? 20);

    void paint(Canvas canvas, Size size) {
      final t = motion.position / _travel;
      double flip(double x) => rtl ? size.width - x : x;
      final cy = size.height / 2;
      final center = Offset(flip(_knob / 2 + motion.position), cy);
      final extent = profile.extent(const Size(_knob, 24), motion.lift);
      paintLensThumb(
        canvas,
        bounds: Rect.fromLTWH(-14, 0, size.width + 28, size.height),
        thumb: Rect.fromCenter(
          center: center,
          width: extent.width,
          height: extent.height,
        ),
        lift: motion.lift,
        pixel: pixel,
        profile: profile,
        dark: style.dark,
        solid: style.reducedTransparency,
        color: const Color(0xffffffff),
        shader: shader,
        rail: (canvas) {
          const r = Radius.circular(3);
          final rail = Rect.fromLTWH(0, cy - 3, size.width, 6);
          canvas.drawRRect(
            RRect.fromRectAndRadius(rail, r),
            Paint()
              ..color = style.dark
                  ? const Color(0x5c787880)
                  : const Color(0x33787878),
          );
          final end = size.width * t.clamp(0.0, 1.0);
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              rtl
                  ? Rect.fromLTRB(
                      size.width - end,
                      rail.top,
                      size.width,
                      rail.bottom,
                    )
                  : Rect.fromLTRB(0, rail.top, end, rail.bottom),
              r,
            ),
            Paint()
              ..color =
                  style.data.accent ??
                  (style.dark
                      ? const Color(0xff0091ff)
                      : const Color(0xff0088ff)),
          );
          final n = widget.divisions;
          if (n != null && n <= 25) {
            final dot = Paint()..color = style.ink.withValues(alpha: 0.28);
            for (var i = 0; i <= n; i++) {
              canvas.drawCircle(
                Offset(_knob / 2 + _travel * i / n, cy + 9),
                1.5,
                dot,
              );
            }
          }
        },
      );
    }

    return Semantics(
      container: true,
      slider: true,
      enabled: enabled,
      label: widget.semanticLabel,
      value: _describe(widget.value),
      increasedValue: _describe(_value((_fraction + step).clamp(0, 1))),
      decreasedValue: _describe(_value((_fraction - step).clamp(0, 1))),
      onIncrease: enabled ? () => _nudge(1) : null,
      onDecrease: enabled ? () => _nudge(-1) : null,
      child: FocusableActionDetector(
        enabled: enabled,
        onShowFocusHighlight: (v) => setState(() => focused = v),
        shortcuts: {
          const SingleActivator(LogicalKeyboardKey.arrowRight): _Nudge(
            rtl ? -1 : 1,
          ),
          const SingleActivator(LogicalKeyboardKey.arrowLeft): _Nudge(
            rtl ? 1 : -1,
          ),
          const SingleActivator(LogicalKeyboardKey.arrowUp): const _Nudge(1),
          const SingleActivator(LogicalKeyboardKey.arrowDown): const _Nudge(-1),
        },
        actions: {
          _Nudge: CallbackAction<_Nudge>(
            onInvoke: (intent) {
              _nudge(intent.direction);
              return null;
            },
          ),
        },
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.hasBoundedWidth
                ? constraints.maxWidth
                : 200.0;
            if (width != _width) {
              _width = width;
              motion.jumpTo(_fraction * _travel);
            }
            return GestureDetector(
              excludeFromSemantics: true,
              behavior: HitTestBehavior.opaque,
              onTapDown: enabled
                  ? (d) {
                      _last = widget.value;
                      _to(d.localPosition.dx, rtl);
                    }
                  : null,
              onTapUp: enabled ? (_) => _end() : null,
              onHorizontalDragStart: enabled
                  ? (d) {
                      _last = widget.value;
                      _to(d.localPosition.dx, rtl);
                    }
                  : null,
              onHorizontalDragUpdate: enabled
                  ? (d) => _to(d.localPosition.dx, rtl)
                  : null,
              onHorizontalDragEnd: enabled ? (_) => _end() : null,
              onHorizontalDragCancel: enabled ? _end : null,
              child: Opacity(
                opacity: enabled ? 1 : 0.45,
                child: FocusRing(
                  visible: focused,
                  color: style.accent,
                  child: CustomPaint(
                    size: Size(width, 52),
                    painter: _LensPainter(motion, paint),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Nudge extends Intent {
  const _Nudge(this.direction);

  final int direction;
}

/// One choice in [LiquidSegments].
@immutable
class LiquidSegment<T> {
  /// Creates a choice.
  const LiquidSegment(this.value, this.label);

  /// What the choice stands for.
  final T value;

  /// The text.
  final String label;
}

/// A segmented control. Tap a segment or slide the lens across.
class LiquidSegments<T> extends StatefulWidget {
  /// Creates a segmented control.
  const LiquidSegments({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
    this.glass = false,
  }) : assert(segments.length > 0);

  /// The choices.
  final List<LiquidSegment<T>> segments;

  /// The value of the selected choice.
  final T selected;

  /// Called with the new value.
  final ValueChanged<T>? onChanged;

  /// Whether the track is glass. Use it directly over a photo, and leave it
  /// off inside a pane.
  final bool glass;

  @override
  State<LiquidSegments<T>> createState() => _LiquidSegmentsState<T>();
}

class _LiquidSegmentsState<T> extends State<LiquidSegments<T>>
    with TickerProviderStateMixin, _LensState {
  double _width = 0;
  int? _preview;

  @override
  LensProfile get profile => LensProfile.segment;

  @override
  double get initialPosition => 0;

  int get _index => math.max(
    0,
    widget.segments.indexWhere((s) => s.value == widget.selected),
  );

  double get _cell => _width / widget.segments.length;

  @override
  void didUpdateWidget(LiquidSegments<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    final x = _index * _cell;
    if (!motion.held && motion.target != x) motion.tapTo(x);
  }

  void _select(int i) {
    final value = widget.segments[i].value;
    motion.moveTo(i * _cell, held: false);
    if (value != widget.selected) {
      LiquidTheme.of(context).selectionFeedback();
      widget.onChanged!(value);
    }
  }

  void _drag(double dx, bool rtl) {
    final last = widget.segments.length - 1;
    var x = (dx - _cell / 2).clamp(0.0, last * _cell);
    if (rtl) x = last * _cell - x;
    final i = (x / _cell).round();
    if (i != (_preview ?? _index)) {
      LiquidTheme.of(context).selectionFeedback();
    }
    setState(() => _preview = i);
    motion.moveTo(x, held: true);
  }

  void _drop({bool cancelled = false}) {
    final i = cancelled ? _index : _preview ?? _index;
    setState(() => _preview = null);
    motion.moveTo(i * _cell, held: false);
    if (i != _index) widget.onChanged!(widget.segments[i].value);
  }

  @override
  Widget build(BuildContext context) {
    final style = LiquidTheme.of(context);
    final enabled = widget.onChanged != null;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final n = widget.segments.length;
    final wash = Color(style.dark ? 0x3d767680 : 0x1f767680);

    void paint(Canvas canvas, Size size) {
      final base = Size(math.max(1, _cell - 4), 28);
      final extent = profile.extent(base, motion.lift);
      final x = rtl ? size.width - _cell - motion.position : motion.position;
      final track = Rect.fromLTWH(0, (size.height - 32) / 2, size.width, 32);
      paintLensThumb(
        canvas,
        bounds: track.inflate(16),
        thumb: Rect.fromCenter(
          center: Offset(x + _cell / 2, size.height / 2),
          width: extent.width,
          height: extent.height,
        ),
        lift: motion.lift,
        pixel: pixel,
        profile: profile,
        dark: style.dark,
        solid: style.reducedTransparency,
        color: !style.dark
            ? const Color(0xffffffff)
            : widget.glass && !style.reducedTransparency
            ? const Color(0x42ffffff)
            : const Color(0xff5a5a5f),
        shader: shader,
        rail: (canvas) => canvas.drawRRect(
          RRect.fromRectAndRadius(track, const Radius.circular(16)),
          Paint()..color = wash,
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : 88.0 * n;
        if (width != _width) {
          _width = width;
          motion.jumpTo(_index * _cell);
        }
        return Opacity(
          opacity: enabled ? 1 : 0.45,
          child: GestureDetector(
            excludeFromSemantics: true,
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: enabled
                ? (d) => _drag(d.localPosition.dx, rtl)
                : null,
            onHorizontalDragUpdate: enabled
                ? (d) => _drag(d.localPosition.dx, rtl)
                : null,
            onHorizontalDragEnd: enabled ? (_) => _drop() : null,
            onHorizontalDragCancel: enabled
                ? () {
                    if (_preview != null) _drop(cancelled: true);
                  }
                : null,
            child: SizedBox(
              width: width,
              height: 48,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  if (widget.glass)
                    const Positioned.fill(
                      top: 8,
                      bottom: 8,
                      child: LiquidGlass(radius: 16),
                    ),
                  Positioned.fill(
                    child: CustomPaint(painter: _LensPainter(motion, paint)),
                  ),
                  Row(
                    children: [
                      for (final (i, segment) in widget.segments.indexed)
                        Expanded(
                          child: _SegmentLabel(
                            label: segment.label,
                            selected: i == (_preview ?? _index),
                            compact: _cell < 64,
                            onTap: enabled ? () => _tap(i) : null,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _tap(int i) {
    motion.moveTo(motion.target, held: true);
    _select(i);
  }
}

class _SegmentLabel extends StatefulWidget {
  const _SegmentLabel({
    required this.label,
    required this.selected,
    required this.compact,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool compact;
  final VoidCallback? onTap;

  @override
  State<_SegmentLabel> createState() => _SegmentLabelState();
}

class _SegmentLabelState extends State<_SegmentLabel> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final style = LiquidTheme.of(context);
    return Semantics(
      container: true,
      button: true,
      inMutuallyExclusiveGroup: true,
      selected: widget.selected,
      enabled: widget.onTap != null,
      label: widget.label,
      excludeSemantics: true,
      onTap: widget.onTap,
      child: FocusableActionDetector(
        enabled: widget.onTap != null,
        mouseCursor: SystemMouseCursors.click,
        onShowFocusHighlight: (v) => setState(() => _focused = v),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onTap?.call();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: Center(
            child: FocusRing(
              visible: _focused,
              color: style.accent,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: style.text(
                    widget.compact ? 12 : 13,
                    weight: widget.selected ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A minus and plus button for whole numbers. Hold to repeat.
class LiquidStepper extends StatefulWidget {
  /// Creates a stepper.
  const LiquidStepper({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max = 100,
    this.step = 1,
    this.semanticLabel,
    this.decreaseLabel = 'Decrease',
    this.increaseLabel = 'Increase',
  }) : assert(min <= max),
       assert(step > 0);

  /// The current value.
  final int value;

  /// Called with the new value.
  final ValueChanged<int>? onChanged;

  /// The lowest value.
  final int min;

  /// The highest value.
  final int max;

  /// How much one tap changes the value.
  final int step;

  /// The accessible name.
  final String? semanticLabel;

  /// Accessible name of the minus button.
  final String decreaseLabel;

  /// Accessible name of the plus button.
  final String increaseLabel;

  @override
  State<LiquidStepper> createState() => _LiquidStepperState();
}

class _LiquidStepperState extends State<LiquidStepper> {
  Timer? _repeat;

  @override
  void dispose() {
    _repeat?.cancel();
    super.dispose();
  }

  void _change(int direction) {
    final next = (widget.value + direction * widget.step).clamp(
      widget.min,
      widget.max,
    );
    if (next == widget.value) {
      _repeat?.cancel();
      return;
    }
    LiquidTheme.of(context).selectionFeedback();
    widget.onChanged?.call(next);
  }

  Widget _half(String label, IconData icon, int direction) {
    final style = LiquidTheme.of(context);
    final enabled =
        widget.onChanged != null &&
        (direction < 0 ? widget.value > widget.min : widget.value < widget.max);
    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      label: label,
      onTap: enabled ? () => _change(direction) : null,
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: GestureDetector(
          excludeFromSemantics: true,
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? () => _change(direction) : null,
          onLongPressStart: enabled
              ? (_) => _repeat = Timer.periodic(
                  const Duration(milliseconds: 90),
                  (_) => _change(direction),
                )
              : null,
          onLongPressEnd: (_) => _repeat?.cancel(),
          onLongPressCancel: () => _repeat?.cancel(),
          child: SizedBox(
            width: 50,
            height: 48,
            child: Icon(
              icon,
              size: 20,
              color: style.ink.withValues(alpha: enabled ? 1 : 0.3),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final style = LiquidTheme.of(context);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: widget.semanticLabel,
      value: '${widget.value}',
      child: SizedBox(
        width: 101,
        height: 48,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              height: 34,
              decoration: BoxDecoration(
                color: Color(style.dark ? 0x3d767680 : 0x1f767680),
                borderRadius: BorderRadius.circular(17),
              ),
            ),
            Row(
              children: [
                _half(widget.decreaseLabel, Icons.remove_rounded, -1),
                Container(
                  width: 1,
                  height: 18,
                  color: style.ink.withValues(alpha: 0.18),
                ),
                _half(widget.increaseLabel, Icons.add_rounded, 1),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
