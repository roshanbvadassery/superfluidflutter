import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Theme;

/// How a pane treats the scene behind it.
enum LiquidMaterial {
  /// Frosted glass. Readable over anything, so use it by default.
  regular,

  /// Nearly transparent glass for controls over photos and video.
  clear,

  /// A thick, sharp lens. The scene curls around its rim, so use it for
  /// cards and panes that should look like liquid.
  clearLarge,

  /// Dense glass for paragraphs, forms and menus.
  panel;

  /// Gaussian sigma of the backdrop, in logical pixels.
  double get diffusion => switch (this) {
    regular => 6,
    clear => 0.6,
    clearLarge => 0.75,
    panel => 12,
  };

  /// Share of the body color mixed over the backdrop by default.
  double get veil => switch (this) {
    regular || clear || clearLarge => 0,
    panel => 0.72,
  };
}

/// Settings shared by every Liquid widget below a [LiquidTheme].
@immutable
class LiquidThemeData {
  /// Creates a theme. Values left null follow the platform.
  const LiquidThemeData({
    this.brightness,
    this.accent,
    this.haptics = true,
    this.reducedTransparency,
    this.reducedMotion,
    this.refraction = 1,
    this.diffusion = 1,
  });

  /// Light or dark glass. Defaults to the surrounding [Theme].
  final Brightness? brightness;

  /// Color of selections and prominent buttons.
  final Color? accent;

  /// Whether controls request haptic feedback.
  final bool haptics;

  /// Replaces glass with an opaque fill. Defaults to on when the platform
  /// asks for high contrast.
  final bool? reducedTransparency;

  /// Removes springs and stretching. Defaults to the platform setting.
  final bool? reducedMotion;

  /// Multiplies how far edges bend the backdrop. 0 is flat, 1 the default.
  final double refraction;

  /// Multiplies the backdrop blur of each material.
  final double diffusion;

  /// A copy with the given fields replaced.
  LiquidThemeData copyWith({
    Brightness? brightness,
    Color? accent,
    bool? haptics,
    bool? reducedTransparency,
    bool? reducedMotion,
    double? refraction,
    double? diffusion,
  }) => LiquidThemeData(
    brightness: brightness ?? this.brightness,
    accent: accent ?? this.accent,
    haptics: haptics ?? this.haptics,
    reducedTransparency: reducedTransparency ?? this.reducedTransparency,
    reducedMotion: reducedMotion ?? this.reducedMotion,
    refraction: refraction ?? this.refraction,
    diffusion: diffusion ?? this.diffusion,
  );

  @override
  bool operator ==(Object other) =>
      other is LiquidThemeData &&
      other.brightness == brightness &&
      other.accent == accent &&
      other.haptics == haptics &&
      other.reducedTransparency == reducedTransparency &&
      other.reducedMotion == reducedMotion &&
      other.refraction == refraction &&
      other.diffusion == diffusion;

  @override
  int get hashCode => Object.hash(
    brightness,
    accent,
    haptics,
    reducedTransparency,
    reducedMotion,
    refraction,
    diffusion,
  );
}

/// Applies a [LiquidThemeData] to the widgets below it.
class LiquidTheme extends InheritedTheme {
  /// Creates a theme scope.
  const LiquidTheme({super.key, required this.data, required super.child});

  /// The settings.
  final LiquidThemeData data;

  /// Resolves the settings for [context] against the platform.
  static LiquidStyle of(BuildContext context) {
    final data =
        context.dependOnInheritedWidgetOfExactType<LiquidTheme>()?.data ??
        const LiquidThemeData();
    return LiquidStyle._(
      data: data,
      dark:
          (data.brightness ?? Theme.of(context).brightness) == Brightness.dark,
      reducedTransparency:
          data.reducedTransparency ??
          MediaQuery.maybeHighContrastOf(context) ??
          false,
      reducedMotion:
          data.reducedMotion ??
          MediaQuery.maybeDisableAnimationsOf(context) ??
          false,
    );
  }

  @override
  Widget wrap(BuildContext context, Widget child) =>
      LiquidTheme(data: data, child: child);

  @override
  bool updateShouldNotify(LiquidTheme oldWidget) => data != oldWidget.data;
}

/// A [LiquidThemeData] with every platform default filled in.
@immutable
class LiquidStyle {
  const LiquidStyle._({
    required this.data,
    required this.dark,
    required this.reducedTransparency,
    required this.reducedMotion,
  });

  /// The unresolved settings.
  final LiquidThemeData data;

  /// Whether glass is dark.
  final bool dark;

  /// Whether glass is replaced by a solid fill.
  final bool reducedTransparency;

  /// Whether springs are skipped.
  final bool reducedMotion;

  /// Solid color behind reduced-transparency surfaces.
  Color get body => dark ? const Color(0xff1c1c1e) : const Color(0xffffffff);

  /// Main text and icon color.
  Color get ink => dark ? const Color(0xfffafbff) : const Color(0xff0a0a0c);

  /// Secondary text color.
  Color get muted => dark ? const Color(0xffd6d6de) : const Color(0xff56565e);

  /// Selection color for text and icons.
  Color get accent =>
      data.accent ?? (dark ? const Color(0xff78bdff) : const Color(0xff0066db));

  /// Fill of prominent buttons. White labels stay readable on the default.
  Color get prominent => data.accent ?? const Color(0xff086ae8);

  /// Text color of destructive actions.
  Color get destructive =>
      dark ? const Color(0xffff6961) : const Color(0xffca232b);

  /// Text on glass at [size]. Inherits the app's font family.
  TextStyle text(
    double size, {
    FontWeight weight = FontWeight.w400,
    Color? color,
  }) => TextStyle(
    inherit: true,
    fontSize: size,
    fontWeight: weight,
    color: color ?? ink,
    decoration: TextDecoration.none,
    letterSpacing: size >= 20 ? -0.4 : -0.1,
    height: 1.25,
  );

  /// A light tick for a changed selection.
  void selectionFeedback() {
    if (data.haptics) HapticFeedback.selectionClick();
  }

  /// A firmer tap for a completed action.
  void actionFeedback() {
    if (data.haptics) HapticFeedback.lightImpact();
  }
}
