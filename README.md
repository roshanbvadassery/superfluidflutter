# liquid_droid

Liquid Glass widgets for Flutter. Real refraction, springy controls, and one
renderer for Android, iOS, web, macOS, Windows and Linux.

<p>
  <img src="doc/today.webp" width="32%" alt="A todo list with glass cards over a sunset">
  <img src="doc/new-task.webp" width="32%" alt="A glass sheet with a calendar">
  <img src="doc/night.webp" width="32%" alt="A slider thumb bending its track at night">
</p>

This is a Flutter port of [LiquidDroid](https://github.com/NiladriHazra/LiquidDroid)
by its contributors. The shader and spring physics are translated from the
original Rust and WGSL.

## Start

```sh
flutter pub add liquid_droid
```

Put a `LiquidGlassHost` on the page. Glass in `child` bends whatever
`backdrop` draws, including lists that scroll and images that move.

```dart
import 'package:liquid_droid/liquid_droid.dart';
import 'package:material_ui/material_ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LiquidDroid.ensureInitialized(); // Optional: glass on the first frame.
  runApp(const MaterialApp(home: Player()));
}

class Player extends StatefulWidget {
  const Player({super.key});

  @override
  State<Player> createState() => _PlayerState();
}

class _PlayerState extends State<Player> {
  bool shuffle = false;

  @override
  Widget build(BuildContext context) => LiquidGlassHost(
    backdrop: const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [Colors.indigo, Colors.orange]),
      ),
    ),
    child: Center(
      child: LiquidPane(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Shuffle'),
            const SizedBox(width: 16),
            LiquidSwitch(
              value: shuffle,
              semanticLabel: 'Shuffle',
              onChanged: (v) => setState(() => shuffle = v),
            ),
          ],
        ),
      ),
    ),
  );
}
```

## Widgets

| For | Use |
| --- | --- |
| Surfaces | `LiquidGlass`, `LiquidPane`, `LiquidMagnifier` |
| Backdrops | `LiquidGlassHost`, `LiquidWallpaperHost` |
| Actions | `LiquidButton`, `LiquidIconButton`, `LiquidToolbar`, `LiquidPressable` |
| Values | `LiquidSwitch`, `LiquidSlider`, `LiquidSegments`, `LiquidStepper` |
| Navigation | `LiquidDock` |
| Text | `LiquidTextField`, `LiquidSearchField` |
| Overlays | `showLiquidSheet`, `showLiquidAlert`, `showLiquidMenu` |
| Dates and times | `LiquidCalendar`, `LiquidTimePicker`, `LiquidTimerPicker`, `LiquidWheelPicker` |

`LiquidTheme` sets brightness, accent, haptics, blur and refraction for
everything below it.

## Good to know

- **Glass over glass.** Panes do not see other panes in the same `child`. For
  a dock above glass cards, nest two hosts, as the [example](example) does.
- **Overlays.** Call `showLiquidSheet` and friends with a `context` from below
  the host, or the sheet gets a plain fill.
- **Cost.** The host draws its backdrop twice in frames where it changes, and
  makes one blurred copy per blur strength. Nothing runs at rest. Lower
  `resolution` if everything on the page is frosted.
- **Platform views**, such as maps and web views, appear as holes in glass.
- **Contrast.** Keep text on `regular` or `panel` glass. Use `clear` only for
  large icons over calm images.
- **Accessibility.** Controls have semantics, keyboard support and
  right-to-left layouts. Reduced motion and high contrast are respected.
- **Material.** This uses `material_ui`. In an app that still imports
  `package:flutter/material.dart`, set `LiquidThemeData.brightness` yourself
  and add `material_ui`'s localizations.

## What is not ported

LiquidDroid has more than this package: the color picker and eyedropper, the
volume and adaptive sliders, message reactions, cascading menus, swipe
actions, adaptive navigation, merging button groups, automatic quality
scaling, HDR highlights and the Rune native renderer.

LiquidDroid's published frame rates do not apply here.

## Example

```sh
cd example
flutter run
```

## License

Apache 2.0. See [LICENSE](LICENSE) and [NOTICE](NOTICE).
