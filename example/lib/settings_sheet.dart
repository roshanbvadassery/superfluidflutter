import 'package:material_ui/material_ui.dart';
import 'package:superfluidflutter/superfluidflutter.dart';

import 'store.dart';
import 'task_sheet.dart';
import 'wallpaper.dart';

Future<void> showSettingsSheet(BuildContext context, TodoStore store) =>
    showLiquidSheet<void>(
      context: context,
      material: LiquidMaterial.regular,
      builder: (_) => ListenableBuilder(
        listenable: store,
        // Reads the theme from the app, so changes show at once.
        builder: (context, _) {
          final look = store.look;
          final dark = look.scene.dark;
          return LiquidTheme(
            data: LiquidThemeData(
              brightness: dark ? Brightness.dark : Brightness.light,
              haptics: look.haptics,
              diffusion: look.frost,
              refraction: look.refraction,
            ),
            child: _Settings(store: store),
          );
        },
      ),
    );

class _Settings extends StatelessWidget {
  const _Settings({required this.store});

  final TodoStore store;

  @override
  Widget build(BuildContext context) {
    final style = LiquidTheme.of(context);
    final look = store.look;
    Widget slider(
      String label,
      double value,
      double max,
      ValueChanged<double> change,
    ) => Row(
      children: [
        SizedBox(width: 96, child: Text(label, style: style.text(17))),
        Expanded(
          child: LiquidSlider(
            value: value,
            max: max,
            semanticLabel: label,
            onChanged: change,
          ),
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Appearance', style: style.text(22, weight: FontWeight.w700)),
        const SizedBox(height: 10),
        LiquidSegments(
          segments: [for (final s in Scene.values) LiquidSegment(s, s.label)],
          selected: look.scene,
          onChanged: (s) => store.look = look.copyWith(scene: s),
        ),
        LiquidSegments(
          segments: const [
            LiquidSegment(true, 'Clear cards'),
            LiquidSegment(false, 'Frosted cards'),
          ],
          selected: look.clear,
          onChanged: (c) => store.look = look.copyWith(clear: c),
        ),
        slider(
          'Frost',
          look.frost,
          2,
          (v) => store.look = look.copyWith(frost: v),
        ),
        slider(
          'Refraction',
          look.refraction,
          1.5,
          (v) => store.look = look.copyWith(refraction: v),
        ),
        SettingRow(
          label: 'Haptic feedback',
          child: LiquidSwitch(
            value: look.haptics,
            semanticLabel: 'Haptic feedback',
            onChanged: (v) => store.look = look.copyWith(haptics: v),
          ),
        ),
      ],
    );
  }
}
