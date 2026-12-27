import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Icons;

import 'buttons.dart';
import 'flex.dart';
import 'glass.dart';
import 'host.dart';
import 'shaders.dart';
import 'spring.dart';
import 'theme.dart';

/// One tab in a [LiquidDock].
@immutable
class LiquidDockItem {
  /// Creates a tab.
  const LiquidDockItem({
    required this.icon,
    required this.label,
    this.selectedIcon,
    this.badge,
  });

  /// The icon.
  final IconData icon;

  /// The icon while selected.
  final IconData? selectedIcon;

  /// The text below the icon.
  final String label;

  /// A short badge, such as a count. Null or empty hides it.
  final String? badge;
}

/// A floating tab bar with a lens that follows the finger.
///
/// Tap a tab, or press and slide to look at several before letting go. Place
/// it at the bottom of a [LiquidGlassHost] child. It keeps clear of the
/// system navigation bar by itself.
class LiquidDock extends StatefulWidget {
  /// Creates a dock.
  const LiquidDock({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    this.onReselect,
    this.onSearch,
    this.searchLabel = 'Search',
    this.actionIcon = Icons.search_rounded,
    this.maxWidth = 620,
    this.margin = const EdgeInsets.fromLTRB(20, 8, 20, 12),
  }) : assert(items.length > 0),
       assert(selectedIndex >= 0 && selectedIndex < items.length);

  /// The tabs.
  final List<LiquidDockItem> items;

  /// Index of the selected tab.
  final int selectedIndex;

  /// Called with the index of a newly selected tab.
  final ValueChanged<int> onSelected;

  /// Called when the selected tab is tapped again.
  final ValueChanged<int>? onReselect;

  /// Shows a round button beside the tabs when set.
  final VoidCallback? onSearch;

  /// Accessible name of the round button.
  final String searchLabel;

  /// Icon of the round button.
  final IconData actionIcon;

  /// Widest the dock grows on large screens.
  final double maxWidth;

  /// Space around the dock, inside the safe area.
  final EdgeInsets margin;

  @override
  State<LiquidDock> createState() => _LiquidDockState();
}

class _LiquidDockState extends State<LiquidDock>
    with SingleTickerProviderStateMixin {
  static const _height = 58.0;
  static const _inset = 6.0;
  // Room around the bar in its picture, for a lens that sticks out.
  static const _bleed = 12.0;

  final BackdropSource _bar = BackdropSource();

  late final LensMotion _motion = LensMotion(this, LensProfile.tab, 0);
  double _cell = 0;
  int? _preview;

  @override
  void initState() {
    super.initState();
    SuperfluidFlutter.ensureInitialized();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motion.reduced = LiquidTheme.of(context).reducedMotion;
  }

  @override
  void didUpdateWidget(LiquidDock oldWidget) {
    super.didUpdateWidget(oldWidget);
    final x = widget.selectedIndex * _cell;
    if (!_motion.held && _motion.target != x) _motion.tapTo(x);
  }

  @override
  void dispose() {
    _motion.dispose();
    _bar.dispose();
    super.dispose();
  }

  double _cursor(double dx, bool rtl) {
    final end = widget.items.length - 1.0;
    final local = ((dx - _inset) / _cell - 0.5).clamp(0.0, end);
    return rtl ? end - local : local;
  }

  void _follow(double dx, bool rtl) {
    final cursor = _cursor(dx, rtl);
    final i = cursor.round();
    if (i != (_preview ?? widget.selectedIndex)) {
      LiquidTheme.of(context).selectionFeedback();
    }
    setState(() => _preview = i);
    _motion.moveTo(cursor * _cell, held: true);
  }

  void _commit(int i) {
    final previewed = _preview == i;
    setState(() => _preview = null);
    _motion.moveTo(i * _cell, held: false);
    if (i == widget.selectedIndex) {
      widget.onReselect?.call(i);
    } else {
      if (!previewed) LiquidTheme.of(context).selectionFeedback();
      widget.onSelected(i);
    }
  }

  void _cancel() {
    if (_preview == null && !_motion.held) return;
    setState(() => _preview = null);
    _motion.moveTo(widget.selectedIndex * _cell, held: false);
  }

  @override
  Widget build(BuildContext context) {
    final style = LiquidTheme.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final n = widget.items.length;
    final bar = LayoutBuilder(
      builder: (context, constraints) {
        final cell = (constraints.maxWidth - 2 * _inset) / n;
        if (cell != _cell) {
          _cell = cell;
          _motion.jumpTo(widget.selectedIndex * cell);
        }
        return GestureDetector(
          excludeFromSemantics: true,
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) {
            final i = _cursor(d.localPosition.dx, rtl).round();
            setState(() => _preview = i);
            _motion.moveTo(i * _cell, held: true);
          },
          onTapUp: (d) => _commit(_cursor(d.localPosition.dx, rtl).round()),
          onHorizontalDragStart: (d) => _follow(d.localPosition.dx, rtl),
          onHorizontalDragUpdate: (d) => _follow(d.localPosition.dx, rtl),
          onHorizontalDragEnd: (_) => _commit(_preview ?? widget.selectedIndex),
          onHorizontalDragCancel: _cancel,
          child: SizedBox(
            height: _height,
            child: AnimatedBuilder(
              animation: _motion,
              builder: (context, tabs) => _bars(context, style, rtl, tabs!),
              child: Row(
                children: [
                  for (final (i, item) in widget.items.indexed)
                    Expanded(
                      child: _DockTab(
                        item: item,
                        selected: i == widget.selectedIndex,
                        highlighted: i == (_preview ?? widget.selectedIndex),
                        compact: cell < 74,
                        onActivate: () => _commit(i),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
    return SafeArea(
      top: false,
      child: Padding(
        padding: widget.margin,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: widget.maxWidth),
            child: Row(
              children: [
                Expanded(child: LiquidFlex(travel: 4, child: bar)),
                if (widget.onSearch != null) ...[
                  const SizedBox(width: 8),
                  LiquidIconButton(
                    icon: widget.actionIcon,
                    label: widget.searchLabel,
                    dimension: _height,
                    iconSize: 25,
                    onPressed: widget.onSearch,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _bars(BuildContext context, LiquidStyle style, bool rtl, Widget tabs) {
    final lift = _motion.lift;
    final size = LensProfile.tab.extent(Size(_cell, 50), lift);
    final w = size.width * _motion.stretch;
    final h = size.height / _motion.stretch;
    final end = (widget.items.length - 1) * _cell;
    final x = _motion.position.clamp(-0.08 * _cell, end + 0.08 * _cell);
    final center = _inset + _cell / 2 + (rtl ? end - x : x);
    final rest = (1 - lift).clamp(0.0, 1.0);
    final raised = lift > 0.01 && !style.reducedTransparency;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    _bar.pixelRatio = dpr;
    Widget face(double inset, Widget child) => Positioned(
      left: inset + center - w / 2,
      top: inset + (_height - h) / 2,
      width: w,
      height: h,
      child: child,
    );
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // The bar, its icons and the resting selection are one picture, so
        // the raised lens bends all of them.
        Positioned.fill(
          left: -_bleed,
          top: -_bleed,
          right: -_bleed,
          bottom: -_bleed,
          child: BackdropCapture(
            source: _bar,
            enabled: raised,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                const Positioned.fill(
                  left: _bleed,
                  top: _bleed,
                  right: _bleed,
                  bottom: _bleed,
                  child: LiquidGlass(radius: _height / 2, interactive: true),
                ),
                face(
                  _bleed,
                  DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(h / 2),
                      color: style.ink.withValues(
                        alpha: (style.dark ? 0.15 : 0.10) * rest,
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  left: _bleed + _inset,
                  top: _bleed,
                  right: _bleed + _inset,
                  bottom: _bleed,
                  child: tabs,
                ),
              ],
            ),
          ),
        ),
        if (raised)
          face(
            0,
            IgnorePointer(
              child: Stack(
                fit: StackFit.expand,
                clipBehavior: Clip.none,
                children: [
                  // Shows the page where the lens hangs over the bar's edge.
                  Opacity(
                    opacity: math.min(1, lift),
                    child: LiquidGlass(
                      radius: h / 2,
                      material: LiquidMaterial.clear,
                      elevation: LiquidElevation.none,
                    ),
                  ),
                  LensOverlay(
                    source: _bar,
                    lift: lift,
                    dark: style.dark,
                    pixel: 1 / dpr,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _DockTab extends StatefulWidget {
  const _DockTab({
    required this.item,
    required this.selected,
    required this.highlighted,
    required this.compact,
    required this.onActivate,
  });

  final LiquidDockItem item;
  final bool selected;
  final bool highlighted;
  final bool compact;
  final VoidCallback onActivate;

  @override
  State<_DockTab> createState() => _DockTabState();
}

class _DockTabState extends State<_DockTab> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final style = LiquidTheme.of(context);
    final item = widget.item;
    final color = widget.highlighted ? style.accent : style.ink;
    final badge = item.badge;
    final hasBadge = badge != null && badge.trim().isNotEmpty;
    return Semantics(
      container: true,
      button: true,
      inMutuallyExclusiveGroup: true,
      selected: widget.selected,
      label: hasBadge ? '${item.label}, $badge' : item.label,
      excludeSemantics: true,
      onTap: widget.onActivate,
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        onShowFocusHighlight: (v) => setState(() => _focused = v),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onActivate();
              return null;
            },
          ),
        },
        child: FocusRing(
          visible: _focused,
          color: style.accent,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    widget.highlighted
                        ? item.selectedIcon ?? item.icon
                        : item.icon,
                    size: 23,
                    color: color,
                  ),
                  const SizedBox(height: 1),
                  // The bar has a fixed height, so large text stops here.
                  MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.3,
                    child: Text(
                      item.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: style.text(
                        widget.compact ? 10 : 11,
                        weight: FontWeight.w500,
                        color: color,
                      ),
                    ),
                  ),
                ],
              ),
              if (hasBadge)
                PositionedDirectional(
                  top: 4,
                  start: 0,
                  end: 0,
                  child: Center(
                    child: FractionalTranslation(
                      translation: Offset(
                        Directionality.of(context) == TextDirection.rtl
                            ? -0.95
                            : 0.95,
                        0,
                      ),
                      child: Container(
                        height: 18,
                        constraints: const BoxConstraints(
                          minWidth: 18,
                          maxWidth: 34,
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xffe43238),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Center(
                          widthFactor: 1,
                          child: Text(
                            badge,
                            maxLines: 1,
                            textScaler: TextScaler.noScaling,
                            style: style.text(
                              11,
                              weight: FontWeight.w600,
                              color: const Color(0xffffffff),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Round icon actions that share one body of glass.
///
/// Neighbors merge like drops of water. Animate [spacing] to pull them apart
/// or let them flow together.
class LiquidToolbar extends StatelessWidget {
  /// Creates a toolbar with one to five actions.
  const LiquidToolbar({
    super.key,
    required this.actions,
    this.spacing = 2,
    this.size = 48,
  }) : assert(actions.length > 0 && actions.length <= 5),
       assert(spacing >= 0),
       assert(size >= 48);

  /// The actions, in reading order.
  final List<LiquidToolbarAction> actions;

  /// Distance between circles. They separate at about 14.
  final double spacing;

  /// Diameter of each circle.
  final double size;

  @override
  Widget build(BuildContext context) {
    final style = LiquidTheme.of(context);
    return LiquidFlex(
      child: TweenAnimationBuilder(
        tween: Tween(end: spacing),
        duration: style.reducedMotion
            ? Duration.zero
            : const Duration(milliseconds: 700),
        curve: const LiquidCurve(damping: 0.5),
        builder: (context, gap, _) {
          final step = size + math.max(0, gap);
          final icons = Row(
            children: [
              for (final (i, action) in actions.indexed) ...[
                if (i > 0) SizedBox(width: step - size),
                LiquidPressable(
                  semanticLabel: action.label,
                  onPressed: action.onPressed,
                  child: SizedBox.square(
                    dimension: size,
                    child: Icon(
                      action.icon,
                      size: size * 0.46,
                      color: style.ink,
                    ),
                  ),
                ),
              ],
            ],
          );
          return SizedBox(
            width: size + step * (actions.length - 1),
            height: size,
            child: actions.length == 1
                ? LiquidGlass(radius: size / 2, interactive: true, child: icons)
                : LiquidGlass.fused(
                    circles: actions.length,
                    interactive: true,
                    child: icons,
                  ),
          );
        },
      ),
    );
  }
}

/// One action in a [LiquidToolbar].
@immutable
class LiquidToolbarAction {
  /// Creates an action.
  const LiquidToolbarAction({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  /// The icon.
  final IconData icon;

  /// The accessible name.
  final String label;

  /// Called on tap. Null disables the action.
  final VoidCallback? onPressed;
}
