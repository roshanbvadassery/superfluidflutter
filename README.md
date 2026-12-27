# liquid_droid

Liquid Glass widgets for Flutter. Real refraction, springy controls, and one
renderer for Android, iOS, web, macOS, Windows and Linux.

<p>
  <img src="doc/drops.webp" width="32%" alt="Glass drops bending the digits of a focus timer">
  <img src="doc/night.webp" width="32%" alt="A dark todo list whose glass cards bend glowing lines">
  <img src="doc/lagoon.webp" width="32%" alt="The same list over a photo of a beach">
</p>

This is a Flutter port of [LiquidDroid](https://github.com/NiladriHazra/LiquidDroid)
by its contributors. The shader and spring physics are translated from the
original Rust and WGSL.

## Start

```sh
flutter pub add liquid_droid material_ui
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
| Motion | `LiquidDrops`, `LiquidFlex`, `LiquidCurve` |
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
- **Contrast.** Text reads best on `regular` or `panel` glass. For text on
  `clear` or `clearLarge`, set `fill` to about 0.4.
- **Merging.** `LiquidToolbar` actions share one body of glass. Change
  `spacing` and they pinch apart or flow together.
- **Touch.** Wrap your own glass in `LiquidFlex` to make it stretch toward the
  finger and wobble back.
- **Platforms.** Tried so far in the iOS simulator and in Chrome-based
  browsers. Android, macOS, Windows and Linux use the same code but have not
  been tested yet. Reports are welcome.
- **Accessibility.** Controls have semantics, keyboard support and
  right-to-left layouts. Reduced motion and high contrast are respected.
- **Material.** This uses `material_ui`. In an app that still imports
  `package:flutter/material.dart`, set `LiquidThemeData.brightness` yourself
  and add `material_ui`'s localizations.

## What is not ported

LiquidDroid has more than this package: the color picker and eyedropper, the
volume and adaptive sliders, message reactions, cascading menus, swipe
actions, adaptive navigation, automatic quality scaling, HDR highlights and
the Rune native renderer.

LiquidDroid's published frame rates do not apply here.

## Examples

`example` is a todo list. [`drops`](https://github.com/roshanbvadassery/liquidflutter/tree/main/drops)
is a focus timer whose glass you can grab, throw, split and merge.

```sh
cd example # or drops
flutter run
```

## License

Apache 2.0. See [LICENSE](LICENSE) and [NOTICE](NOTICE).
