import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:superfluidflutter/superfluidflutter.dart';

Widget app(Widget child, {LiquidThemeData theme = const LiquidThemeData()}) =>
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: LiquidTheme(
        data: theme,
        child: LiquidGlassHost(
          backdrop: const ColoredBox(color: Color(0xff102040)),
          child: Center(child: child),
        ),
      ),
    );

Future<double Function(double x, double y)> brightness(
  WidgetTester tester,
) async {
  final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer;
  final ratio = tester.view.devicePixelRatio;
  late ui.Image image;
  late ByteData data;
  await tester.runAsync(() async {
    image = await layer.toImage(Offset.zero & tester.view.physicalSize);
    data = (await image.toByteData())!;
  });
  return (double x, double y) {
    final i = ((y * ratio).round() * image.width + (x * ratio).round()) * 4;
    return (data.getUint8(i) + data.getUint8(i + 1) + data.getUint8(i + 2)) /
        765;
  };
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await SuperfluidFlutter.ensureInitialized();
  });

  const box = Key('box');

  testWidgets('flex swells, follows the finger and settles', (tester) async {
    await tester.pumpWidget(
      app(
        const LiquidFlex(
          child: ColoredBox(
            key: box,
            color: Color(0xff00ff00),
            child: SizedBox(width: 100, height: 60),
          ),
        ),
      ),
    );
    final rest = tester.getRect(find.byKey(box));
    final finger = await tester.startGesture(rest.center);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 32));
    expect(tester.getRect(find.byKey(box)).width, greaterThan(rest.width));
    await finger.moveBy(const Offset(80, 0));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final pulled = tester.getRect(find.byKey(box));
    expect(pulled.center.dx, greaterThan(rest.center.dx + 3));
    expect(
      pulled.width / rest.width,
      greaterThan(pulled.height / rest.height),
      reason: 'it stretches along the pull',
    );
    await finger.up();
    var lowest = double.infinity;
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      final x = tester.getRect(find.byKey(box)).center.dx;
      if (x < lowest) lowest = x;
    }
    expect(lowest, lessThan(rest.center.dx - 0.2), reason: 'it wobbles');
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(box)), rest);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('flex stays still with reduced motion', (tester) async {
    await tester.pumpWidget(
      app(
        const LiquidFlex(
          child: ColoredBox(
            key: box,
            color: Color(0xff00ff00),
            child: SizedBox(width: 100, height: 60),
          ),
        ),
        theme: const LiquidThemeData(reducedMotion: true),
      ),
    );
    final rest = tester.getRect(find.byKey(box));
    final finger = await tester.startGesture(rest.center);
    await finger.moveBy(const Offset(50, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.getRect(find.byKey(box)), rest);
    await finger.up();
  });

  testWidgets('toolbar circles merge when close and part when far', (
    tester,
  ) async {
    // Brightness halfway between the circles, relative to the page.
    Future<double> neck(double spacing) async {
      await tester.pumpWidget(
        app(
          LiquidToolbar(
            spacing: spacing,
            actions: [
              for (final label in ['A', 'B'])
                LiquidToolbarAction(
                  icon: Icons.circle_outlined,
                  label: label,
                  onPressed: () {},
                ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      final at = await brightness(tester);
      return at(400, 300) - at(20, 20);
    }

    expect(await neck(3), greaterThan(0.08));
    expect(await neck(24).then((v) => v.abs()), lessThan(0.02));
  });

  testWidgets('drops merge when close, part when far, and skip rebuilds', (
    tester,
  ) async {
    final drops = ValueNotifier<List<LiquidDrop>>(const []);
    addTearDown(drops.dispose);
    // Dark glass is a little brighter than the page, even in a flat neck.
    await tester.pumpWidget(
      app(
        LiquidDrops(drops: drops),
        theme: const LiquidThemeData(brightness: Brightness.dark),
      ),
    );
    Future<double> middle(double gap) async {
      drops.value = [
        LiquidDrop(Offset(400 - 40 - gap / 2, 300), 40),
        LiquidDrop(Offset(400 + 40 + gap / 2, 300), 40),
      ];
      await tester.pump();
      final at = await brightness(tester);
      return at(400, 300) - at(20, 20);
    }

    expect(await middle(6), greaterThan(0.015), reason: 'a neck joins them');
    expect(await middle(120), lessThan(0.005), reason: 'only the page shows');
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('dock lens draws only while moving', (tester) async {
    var index = 0;
    await tester.pumpWidget(
      app(
        StatefulBuilder(
          builder: (context, setState) => LiquidDock(
            selectedIndex: index,
            onSelected: (i) => setState(() => index = i),
            items: const [
              LiquidDockItem(icon: Icons.sunny, label: 'One'),
              LiquidDockItem(icon: Icons.inbox, label: 'Two'),
            ],
          ),
        ),
      ),
    );
    Finder lens() => find.byWidgetPredicate(
      (w) => w.runtimeType.toString() == 'LensOverlay',
    );
    await tester.pumpAndSettle();
    expect(lens(), findsNothing);
    await tester.tap(find.text('Two'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pump(const Duration(milliseconds: 60));
    expect(lens(), findsOneWidget);
    await tester.pumpAndSettle();
    expect(index, 1);
    expect(lens(), findsNothing);
  });

  test('curve starts at 0, overshoots and lands on 1', () {
    const curve = LiquidCurve();
    expect(curve.transform(0), 0);
    expect(curve.transform(1), 1);
    expect(curve.transform(0.999), closeTo(1, 0.01));
    final peak = [for (var t = 0.0; t < 1; t += 0.01) curve.transform(t)]
        .reduce((a, b) => a > b ? a : b);
    expect(peak, greaterThan(1.03));
  });
}
