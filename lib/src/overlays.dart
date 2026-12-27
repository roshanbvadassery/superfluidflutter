import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Icons, MaterialLocalizations;

import 'buttons.dart';
import 'flex.dart';
import 'glass.dart';
import 'host.dart';
import 'theme.dart';

/// Slides a glass sheet up from the bottom.
///
/// The sheet refracts the [LiquidGlassHost] around [context]. Drag it down,
/// tap outside or pop the navigator to close it. The future completes with
/// the value passed to `Navigator.pop`.
Future<T?> showLiquidSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool dismissible = true,
  LiquidMaterial material = LiquidMaterial.panel,
}) {
  final navigator = Navigator.of(context);
  return navigator.push(
    _SheetRoute<T>(
      builder: builder,
      themes: _Themes(context, navigator),
      dismissible: dismissible,
      material: material,
      label: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    ),
  );
}

class _SheetRoute<T> extends PopupRoute<T> {
  _SheetRoute({
    required this.builder,
    required this.themes,
    required this.dismissible,
    required this.material,
    required this.label,
  });

  final WidgetBuilder builder;
  final _Themes themes;
  final bool dismissible;
  final LiquidMaterial material;
  final String label;

  @override
  Color get barrierColor => const Color(0x33000000);

  @override
  bool get barrierDismissible => dismissible;

  @override
  String get barrierLabel => label;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 460);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 280);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => themes.wrap(
    _Sheet(
      route: this,
      child: Builder(builder: builder),
    ),
  );
}

class _Sheet extends StatefulWidget {
  const _Sheet({required this.route, required this.child});

  final _SheetRoute<dynamic> route;
  final Widget child;

  @override
  State<_Sheet> createState() => _SheetState();
}

class _SheetState extends State<_Sheet> with SingleTickerProviderStateMixin {
  // Drag distance as a fraction of the sheet height, apart from the route's
  // own progress so either can finish without disturbing the other.
  late final AnimationController _drag = AnimationController.unbounded(
    vsync: this,
  );
  final GlobalKey _surface = GlobalKey();

  @override
  void dispose() {
    _drag.dispose();
    super.dispose();
  }

  double get _height => math.max(1, _surface.currentContext?.size?.height ?? 1);

  void _update(DragUpdateDetails d) {
    if (!widget.route.dismissible) return;
    final delta = d.delta.dy / _height;
    // Pulling up past the top meets resistance.
    _drag.value += _drag.value + delta < 0 ? delta * 0.12 : delta;
  }

  void _end(DragEndDetails d) {
    if (!widget.route.dismissible) return;
    final velocity = d.velocity.pixelsPerSecond.dy;
    // Where the sheet would coast to within a quarter second.
    final projected = _drag.value + velocity * 0.25 / _height;
    if (projected > 0.5) {
      Navigator.of(context).pop();
      return;
    }
    _drag.animateWith(
      SpringSimulation(
        SpringDescription.withDampingRatio(
          mass: 1,
          stiffness: 320,
          ratio: 0.85,
        ),
        _drag.value,
        0,
        velocity / _height,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final style = LiquidTheme.of(context);
    final media = MediaQuery.of(context);
    final entrance = CurvedAnimation(
      parent: widget.route.animation!,
      curve: style.reducedMotion
          ? Curves.linear
          : const Cubic(0.2, 0.9, 0.25, 1),
      reverseCurve: Curves.easeInCubic.flipped,
    );
    return Align(
      alignment: Alignment.bottomCenter,
      child: AnimatedBuilder(
        animation: Listenable.merge([entrance, _drag]),
        builder: (context, child) => FractionalTranslation(
          translation: Offset(0, (1 - entrance.value) * 1.1 + _drag.value),
          child: child,
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            8,
            media.padding.top + 24,
            8,
            8 + math.max(media.viewInsets.bottom, media.padding.bottom * 0.5),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: LiquidGlass(
              key: _surface,
              radius: 36,
              material: widget.route.material,
              elevation: LiquidElevation.high,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onVerticalDragUpdate: _update,
                onVerticalDragEnd: _end,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      margin: const EdgeInsets.only(top: 8, bottom: 4),
                      width: 36,
                      height: 5,
                      decoration: BoxDecoration(
                        color: style.ink.withValues(alpha: 0.24),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    Flexible(
                      child: SingleChildScrollView(
                        physics: const ClampingScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                        child: DefaultTextStyle.merge(
                          style: style.text(16),
                          child: widget.child,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A button in a [showLiquidAlert].
@immutable
class LiquidAlertAction<T> {
  /// Creates an action that closes the alert with [value].
  const LiquidAlertAction({
    required this.label,
    this.value,
    this.emphasis = LiquidEmphasis.regular,
  });

  /// The text.
  final String label;

  /// What the alert's future completes with.
  final T? value;

  /// The role.
  final LiquidEmphasis emphasis;
}

/// Shows a glass alert and completes with the chosen action's value.
Future<T?> showLiquidAlert<T>({
  required BuildContext context,
  required String title,
  String? message,
  required List<LiquidAlertAction<T>> actions,
  bool dismissible = false,
}) {
  assert(actions.isNotEmpty);
  final navigator = Navigator.of(context, rootNavigator: true);
  return navigator.push(
    _FloatingRoute<T>(
      themes: _Themes(context, navigator),
      dim: const Color(0x40000000),
      dismissible: dismissible,
      label: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      builder: (context, animation) {
        final style = LiquidTheme.of(context);
        final buttons = [
          for (final action in actions)
            LiquidButton(
              label: action.label,
              emphasis: action.emphasis,
              size: LiquidButtonSize.medium,
              expand: true,
              onPressed: () => Navigator.of(context).pop(action.value),
            ),
        ];
        return SafeArea(
          child: Center(
            child: _Pop(
              animation: animation,
              alignment: Alignment.center,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 320),
                child: Semantics(
                  scopesRoute: true,
                  namesRoute: true,
                  explicitChildNodes: true,
                  label: title,
                  child: LiquidPane(
                    radius: 32,
                    material: LiquidMaterial.panel,
                    elevation: LiquidElevation.high,
                    padding: const EdgeInsets.fromLTRB(20, 22, 20, 14),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          title,
                          style: style.text(18, weight: FontWeight.w600),
                        ),
                        if (message != null) ...[
                          const SizedBox(height: 6),
                          Text(message, style: style.text(15)),
                        ],
                        const SizedBox(height: 14),
                        if (buttons.length == 2)
                          Row(
                            children: [
                              Expanded(child: buttons[0]),
                              const SizedBox(width: 10),
                              Expanded(child: buttons[1]),
                            ],
                          )
                        else
                          ...buttons,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// One row in a [showLiquidMenu].
@immutable
class LiquidMenuItem<T> {
  /// Creates a row.
  const LiquidMenuItem({
    required this.value,
    required this.label,
    this.icon,
    this.checked = false,
    this.enabled = true,
    this.destructive = false,
    this.separated = false,
  });

  /// What the menu's future completes with.
  final T value;

  /// The text.
  final String label;

  /// An icon after the text.
  final IconData? icon;

  /// Whether to show a check mark.
  final bool checked;

  /// Whether the row can be chosen.
  final bool enabled;

  /// Whether the text is red.
  final bool destructive;

  /// Whether a line precedes the row.
  final bool separated;
}

/// Grows a glass menu out of the widget that owns [context].
Future<T?> showLiquidMenu<T>({
  required BuildContext context,
  required List<LiquidMenuItem<T>> items,
}) {
  final navigator = Navigator.of(context);
  final overlay = navigator.overlay!.context.findRenderObject()! as RenderBox;
  final box = context.findRenderObject()! as RenderBox;
  final anchor = MatrixUtils.transformRect(
    box.getTransformTo(overlay),
    Offset.zero & box.size,
  );
  return navigator.push(
    _FloatingRoute<T>(
      themes: _Themes(context, navigator),
      dim: null,
      dismissible: true,
      label: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      builder: (context, animation) {
        final media = MediaQuery.of(context);
        final below =
            anchor.center.dy < media.size.height / 2 ||
            anchor.top < media.size.height * 0.35;
        final right = anchor.center.dx > media.size.width / 2;
        return CustomSingleChildLayout(
          delegate: _MenuLayout(anchor, media.padding, below: below),
          child: _Pop(
            animation: animation,
            alignment: Alignment(right ? 0.86 : -0.86, below ? -1.1 : 1.1),
            from: const Size(0.22, 0.1),
            child: _Menu(items: items),
          ),
        );
      },
    ),
  );
}

class _MenuLayout extends SingleChildLayoutDelegate {
  const _MenuLayout(this.anchor, this.padding, {required this.below});

  final Rect anchor;
  final EdgeInsets padding;
  final bool below;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final room = below
        ? constraints.maxHeight - padding.bottom - anchor.bottom - 16
        : anchor.top - padding.top - 16;
    return BoxConstraints(
      maxWidth: math.min(260, math.max(0, constraints.maxWidth - 24)),
      maxHeight: math.max(64, room),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size child) {
    final end = math.max(12.0, size.width - child.width - 12);
    final x = anchor.center.dx > size.width / 2
        ? anchor.right - child.width
        : anchor.left;
    return Offset(
      x.clamp(12.0, end),
      below ? anchor.bottom + 8 : anchor.top - child.height - 8,
    );
  }

  @override
  bool shouldRelayout(_MenuLayout oldDelegate) =>
      anchor != oldDelegate.anchor ||
      padding != oldDelegate.padding ||
      below != oldDelegate.below;
}

class _Menu<T> extends StatelessWidget {
  const _Menu({required this.items});

  final List<LiquidMenuItem<T>> items;

  @override
  Widget build(BuildContext context) {
    final style = LiquidTheme.of(context);
    final checks = items.any((i) => i.checked);
    return LiquidGlass(
      radius: 26,
      elevation: LiquidElevation.high,
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (i, item) in items.indexed) ...[
              if (item.separated && i > 0)
                Container(
                  height: 1,
                  margin: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 4,
                  ),
                  color: style.ink.withValues(alpha: 0.12),
                ),
              _MenuRow(item: item, checks: checks),
            ],
          ],
        ),
      ),
    );
  }
}

class _MenuRow<T> extends StatefulWidget {
  const _MenuRow({required this.item, required this.checks});

  final LiquidMenuItem<T> item;
  final bool checks;

  @override
  State<_MenuRow<T>> createState() => _MenuRowState<T>();
}

class _MenuRowState<T> extends State<_MenuRow<T>> {
  bool _hot = false;

  void _choose() {
    LiquidTheme.of(context).selectionFeedback();
    Navigator.of(context).pop(widget.item.value);
  }

  @override
  Widget build(BuildContext context) {
    final style = LiquidTheme.of(context);
    final item = widget.item;
    final color = !item.enabled
        ? style.muted.withValues(alpha: 0.62)
        : item.destructive
        ? style.destructive
        : style.ink;
    void hot(bool value) => setState(() => _hot = value);
    return Semantics(
      container: true,
      button: true,
      enabled: item.enabled,
      checked: widget.checks ? item.checked : null,
      label: item.label,
      excludeSemantics: true,
      onTap: item.enabled ? _choose : null,
      child: FocusableActionDetector(
        enabled: item.enabled,
        mouseCursor: item.enabled
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        onShowHoverHighlight: hot,
        onShowFocusHighlight: hot,
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              _choose();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: item.enabled ? (_) => hot(true) : null,
          onTapCancel: item.enabled ? () => hot(false) : null,
          onTap: item.enabled ? _choose : null,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 8),
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: style.ink.withValues(alpha: _hot ? 0.09 : 0),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                if (widget.checks)
                  SizedBox(
                    width: 28,
                    child: item.checked
                        ? Icon(Icons.check_rounded, size: 20, color: color)
                        : null,
                  ),
                Expanded(
                  child: Text(item.label, style: style.text(16, color: color)),
                ),
                if (item.icon != null) ...[
                  const SizedBox(width: 12),
                  Icon(item.icon, size: 21, color: color),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Scales and fades a floating surface in from [alignment].
class _Pop extends StatelessWidget {
  const _Pop({
    required this.animation,
    required this.alignment,
    required this.child,
    this.from = const Size(0.7, 0.7),
  });

  /// Starting size as a share of the final one.
  final Size from;

  final Animation<double> animation;
  final Alignment alignment;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final fade = CurvedAnimation(
      parent: animation,
      curve: const Interval(0, 0.45, curve: Curves.easeOut),
      reverseCurve: Curves.easeIn,
    );
    if (LiquidTheme.of(context).reducedMotion) {
      return FadeTransition(opacity: fade, child: child);
    }
    // The height lags behind the width, so the drop bulges as it opens.
    final wide = CurvedAnimation(
      parent: animation,
      curve: const LiquidCurve(damping: 0.62),
      reverseCurve: Curves.easeInCubic,
    );
    final tall = CurvedAnimation(
      parent: animation,
      curve: const LiquidCurve(damping: 0.55, cycles: 1.3),
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: fade,
      child: AnimatedBuilder(
        animation: animation,
        builder: (context, child) => Transform(
          alignment: alignment,
          transform: Matrix4.diagonal3Values(
            from.width + (1 - from.width) * wide.value,
            from.height + (1 - from.height) * tall.value,
            1,
          ),
          child: child,
        ),
        child: child,
      ),
    );
  }
}

class _FloatingRoute<T> extends PopupRoute<T> {
  _FloatingRoute({
    required this.builder,
    required this.themes,
    required this.dim,
    required this.dismissible,
    required this.label,
  });

  final Widget Function(BuildContext, Animation<double>) builder;
  final _Themes themes;
  final Color? dim;
  final bool dismissible;
  final String label;

  @override
  Color? get barrierColor => dim;

  @override
  bool get barrierDismissible => dismissible;

  @override
  String get barrierLabel => label;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 560);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 170);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => themes.wrap(Builder(builder: (context) => builder(context, animation)));
}

/// Carries the caller's theme and page backdrop into a route.
class _Themes {
  _Themes(BuildContext context, NavigatorState navigator)
    : _captured = InheritedTheme.capture(from: context, to: navigator.context),
      _source = PageScope.read(context) ?? BackdropScope.of(context);

  final CapturedThemes _captured;
  final BackdropSource? _source;

  Widget wrap(Widget child) =>
      _captured.wrap(BackdropScope(source: _source, child: child));
}
