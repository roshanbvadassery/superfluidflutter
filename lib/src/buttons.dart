import 'dart:math' as math;

import 'package:material_ui/material_ui.dart' show Tooltip;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'glass.dart';
import 'spring.dart';
import 'theme.dart';

/// Role of a [LiquidButton].
enum LiquidEmphasis {
  /// Neutral glass.
  regular,

  /// Accent-colored glass for the main action.
  prominent,

  /// Red glass for actions that delete something.
  destructive,
}

/// Height of a [LiquidButton].
enum LiquidButtonSize {
  /// 32 pixels.
  small(32, 14, 14),

  /// 40 pixels.
  medium(40, 16, 18),

  /// 50 pixels.
  large(50, 17, 22);

  const LiquidButtonSize(this.height, this.fontSize, this.padding);

  /// Height of the visible glass. The touch target is at least 48.
  final double height;

  /// Label size.
  final double fontSize;

  /// Horizontal padding.
  final double padding;
}

const _destructive = Color(0xffc51e28);

Color? _tint(LiquidStyle style, LiquidEmphasis emphasis) => switch (emphasis) {
  LiquidEmphasis.regular => null,
  LiquidEmphasis.prominent => style.prominent,
  LiquidEmphasis.destructive => _destructive,
};

/// A glass capsule with a label. It swells under the finger and lights up
/// where it is touched.
class LiquidButton extends StatelessWidget {
  /// Creates a button. A null [onPressed] disables it.
  const LiquidButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.emphasis = LiquidEmphasis.regular,
    this.size = LiquidButtonSize.large,
    this.material = LiquidMaterial.regular,
    this.expand = false,
  });

  /// The text.
  final String label;

  /// Called on tap.
  final VoidCallback? onPressed;

  /// An icon before the label.
  final IconData? icon;

  /// The role.
  final LiquidEmphasis emphasis;

  /// The height.
  final LiquidButtonSize size;

  /// Glass recipe for [LiquidEmphasis.regular].
  final LiquidMaterial material;

  /// Whether to fill the available width.
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final style = LiquidTheme.of(context);
    final tint = _tint(style, emphasis);
    final ink = tint == null ? style.ink : const Color(0xffffffff);
    return LiquidPressable(
      onPressed: onPressed,
      semanticLabel: label,
      child: LiquidGlass(
        radius: size.height / 2,
        material: material,
        tint: tint,
        interactive: onPressed != null,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: size.height, minWidth: 48),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: size.padding),
            child: Row(
              mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: size.fontSize + 4, color: ink),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: style.text(
                      size.fontSize,
                      weight: FontWeight.w500,
                      color: ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A round glass button.
class LiquidIconButton extends StatelessWidget {
  /// Creates a button. [label] names it for screen readers and the tooltip.
  const LiquidIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.onLongPress,
    this.emphasis = LiquidEmphasis.regular,
    this.material = LiquidMaterial.regular,
    this.dimension = 48,
    this.iconSize = 23,
  });

  /// The icon.
  final IconData icon;

  /// The accessible name.
  final String label;

  /// Called on tap. Null disables the button.
  final VoidCallback? onPressed;

  /// Called on a long press.
  final VoidCallback? onLongPress;

  /// The role.
  final LiquidEmphasis emphasis;

  /// Glass recipe for [LiquidEmphasis.regular].
  final LiquidMaterial material;

  /// Diameter.
  final double dimension;

  /// Icon size.
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final style = LiquidTheme.of(context);
    final tint = _tint(style, emphasis);
    final button = LiquidPressable(
      onPressed: onPressed,
      onLongPress: onLongPress,
      semanticLabel: label,
      child: LiquidGlass(
        radius: dimension / 2,
        material: material,
        tint: tint,
        interactive: onPressed != null,
        child: SizedBox.square(
          dimension: dimension,
          child: Icon(
            icon,
            size: iconSize,
            color: tint == null ? style.ink : const Color(0xffffffff),
          ),
        ),
      ),
    );
    if (onLongPress != null || Overlay.maybeOf(context) == null) return button;
    return Tooltip(message: label, excludeFromSemantics: true, child: button);
  }
}

/// Gives any widget the press motion, focus and semantics of a glass button.
class LiquidPressable extends StatefulWidget {
  /// Creates a pressable area.
  const LiquidPressable({
    super.key,
    required this.child,
    required this.onPressed,
    this.onLongPress,
    this.semanticLabel,
    this.haptics = true,
  });

  /// The visible surface.
  final Widget child;

  /// Called on tap. Null disables the area.
  final VoidCallback? onPressed;

  /// Called on a long press.
  final VoidCallback? onLongPress;

  /// Replaces the semantics of [child].
  final String? semanticLabel;

  /// Whether a tap requests feedback.
  final bool haptics;

  @override
  State<LiquidPressable> createState() => _LiquidPressableState();
}

class _LiquidPressableState extends State<LiquidPressable>
    with SingleTickerProviderStateMixin {
  final LiquidSpring _press = LiquidSpring(0);
  late final _ticker = createTicker(_tick);
  Duration? _last;
  bool _focused = false;

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _go(double target) {
    if (LiquidTheme.of(context).reducedMotion) return;
    _press.target = target;
    if (!_ticker.isActive && _press.active) {
      _last = null;
      _ticker.start();
    }
  }

  void _tick(Duration now) {
    final dt = _last == null
        ? 1 / 120
        : (now - _last!).inMicroseconds / Duration.microsecondsPerSecond;
    _last = now;
    final down = _press.target == 1;
    setState(
      () => _press.step(
        dt,
        response: down ? 0.22 : 0.42,
        damping: down ? 0.85 : 0.52,
      ),
    );
    if (!_press.active) _ticker.stop();
  }

  void _activate() {
    if (widget.haptics) LiquidTheme.of(context).actionFeedback();
    widget.onPressed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final style = LiquidTheme.of(context);
    final enabled = widget.onPressed != null;
    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      label: widget.semanticLabel,
      excludeSemantics: widget.semanticLabel != null,
      onTap: enabled ? _activate : null,
      onLongPress: widget.onLongPress,
      child: FocusableActionDetector(
        enabled: enabled,
        mouseCursor: enabled
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        onShowFocusHighlight: (v) => setState(() => _focused = v),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              _activate();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTapDown: enabled ? (_) => _go(1) : null,
          onTapUp: enabled ? (_) => _go(0) : null,
          onTapCancel: enabled ? () => _go(0) : null,
          onTap: enabled ? _activate : null,
          onLongPress: widget.onLongPress,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: _PressScale(
                amount: _press.value,
                child: FocusRing(
                  visible: _focused,
                  color: style.accent,
                  child: Opacity(
                    opacity: enabled ? 1 : 0.45,
                    child: widget.child,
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

/// Scales by a fixed distance, so a wide button does not hit its neighbors.
class _PressScale extends SingleChildRenderObjectWidget {
  const _PressScale({required this.amount, required Widget super.child});

  final double amount;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderPressScale(amount);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderPressScale renderObject,
  ) => renderObject.amount = amount;
}

class _RenderPressScale extends RenderProxyBox {
  _RenderPressScale(this._amount);

  double _amount;
  set amount(double value) {
    if (value == _amount) return;
    _amount = value;
    markNeedsPaint();
  }

  Matrix4 get _transform {
    final lift = (13.5 / math.max(1, size.width)).clamp(0.032, 0.108) * _amount;
    final center = size.center(Offset.zero);
    return Matrix4.translationValues(center.dx, center.dy, 0)
      ..scaleByDouble(1 + lift, 1 + lift * 0.85, 1, 1)
      ..translateByDouble(-center.dx, -center.dy, 0, 1);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.multiply(_transform);

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_amount == 0) {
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

/// Outlines a control reached with the keyboard.
class FocusRing extends StatelessWidget {
  /// Creates a ring.
  const FocusRing({
    super.key,
    required this.visible,
    required this.color,
    required this.child,
    this.radius = 30,
  });

  /// Whether the ring is drawn.
  final bool visible;

  /// The ring color.
  final Color color;

  /// Corner radius.
  final double radius;

  /// The control.
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    position: DecorationPosition.foreground,
    decoration: visible
        ? BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color: color,
              width: 2,
              strokeAlign: BorderSide.strokeAlignOutside,
            ),
          )
        : const BoxDecoration(),
    child: child,
  );
}
