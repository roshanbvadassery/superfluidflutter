import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

/// Package-wide setup.
abstract final class SuperfluidFlutter {
  static final ValueNotifier<bool> _ready = ValueNotifier(false);
  static Future<void>? _loading;

  /// Whether the glass shaders are compiled.
  static ValueListenable<bool> get ready => _ready;

  /// Compiles the shaders.
  ///
  /// Optional. Widgets call this themselves and show a plain fill until it
  /// completes. Await it in `main` for glass on the very first frame.
  static Future<void> ensureInitialized() => _loading ??= _load();

  static Future<void> _load() async {
    try {
      glassProgram = await _program('glass');
      dropsProgram = await _program('drops');
      lensProgram = await _program('lens');
      loupeProgram = await _program('loupe');
      _ready.value = true;
    } catch (error, stack) {
      // Controls keep working with their plain fill.
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'superfluidflutter',
          context: ErrorDescription('while compiling the glass shaders'),
        ),
      );
    }
  }

  static Future<ui.FragmentProgram> _program(String name) async {
    try {
      return await ui.FragmentProgram.fromAsset(
        'packages/superfluidflutter/shaders/$name.frag',
      );
    } catch (_) {
      // The key has no package prefix inside this package's own tests.
      return ui.FragmentProgram.fromAsset('shaders/$name.frag');
    }
  }
}

/// Surface material. Null until loaded.
ui.FragmentProgram? glassProgram;

/// Free-moving drops. Null until loaded.
ui.FragmentProgram? dropsProgram;

/// Moving control lens. Null until loaded.
ui.FragmentProgram? lensProgram;

/// Magnifier. Null until loaded.
ui.FragmentProgram? loupeProgram;
