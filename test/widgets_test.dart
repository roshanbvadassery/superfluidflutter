import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:superfluidflutter/superfluidflutter.dart';

Widget app(
  Widget child, {
  Widget? backdrop,
  LiquidThemeData theme = const LiquidThemeData(),
  TextDirection direction = TextDirection.ltr,
}) => MaterialApp(
  debugShowCheckedModeBanner: false,
  home: Directionality(
    textDirection: direction,
    child: LiquidTheme(
      data: theme,
      child: LiquidGlassHost(
        backdrop: backdrop ?? const ColoredBox(color: Color(0xff3366cc)),
        child: Center(child: child),
      ),
    ),
  ),
);

/// Reads pixels of the whole screen.
Future<Color Function(int x, int y)> pixels(WidgetTester tester) async {
  final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer;
  final size = tester.view.physicalSize / tester.view.devicePixelRatio;
  late ui.Image image;
  late ByteData data;
  await tester.runAsync(() async {
    // The root layer already scales by the device pixel ratio.
    image = await layer.toImage(Offset.zero & tester.view.physicalSize);
    data = (await image.toByteData())!;
  });
  final ratio = tester.view.devicePixelRatio;
  final width = (size.width * ratio).ceil();
  return (int x, int y) {
    final i = ((y * ratio).round() * width + (x * ratio).round()) * 4;
    return Color.fromARGB(
      data.getUint8(i + 3),
      data.getUint8(i),
      data.getUint8(i + 1),
      data.getUint8(i + 2),
    );
  };
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await SuperfluidFlutter.ensureInitialized();
  });

  test('shaders compile', () => expect(SuperfluidFlutter.ready.value, isTrue));

  group('glass', () {
    testWidgets('shows the backdrop through it', (tester) async {
      Future<Color> center(Color color) async {
        await tester.pumpWidget(
          app(
            const LiquidGlass(
              material: LiquidMaterial.clear,
              child: SizedBox(width: 200, height: 120),
            ),
            backdrop: ColoredBox(color: color),
          ),
        );
        await tester.pump();
        return (await pixels(tester))(400, 300);
      }

      final red = await center(const Color(0xffdd2211));
      final blue = await center(const Color(0xff1122dd));
      expect(red.r, greaterThan(red.b + 0.3));
      expect(blue.b, greaterThan(blue.r + 0.3));
    });

    testWidgets('samples the point it covers', (tester) async {
      await tester.pumpWidget(
        app(
          const LiquidGlass(
            material: LiquidMaterial.clear,
            child: SizedBox(width: 400, height: 200),
          ),
          backdrop: const Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: ColoredBox(color: Color(0xffdd2211))),
              Expanded(child: ColoredBox(color: Color(0xff1122dd))),
            ],
          ),
        ),
      );
      await tester.pump();
      final at = await pixels(tester);
      final top = at(400, 250), bottom = at(400, 350);
      expect(top.r, greaterThan(top.b), reason: 'red half is on top');
      expect(bottom.b, greaterThan(bottom.r), reason: 'blue half is below');
    });

    testWidgets('follows a scrolling backdrop without a rebuild', (
      tester,
    ) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpWidget(
        app(
          const LiquidGlass(
            material: LiquidMaterial.clear,
            child: SizedBox(width: 200, height: 120),
          ),
          backdrop: ListView(
            controller: scroll,
            children: const [
              SizedBox(
                height: 600,
                child: ColoredBox(color: Color(0xffdd2211)),
              ),
              SizedBox(
                height: 600,
                child: ColoredBox(color: Color(0xff1122dd)),
              ),
            ],
          ),
        ),
      );
      await tester.pump();
      final before = (await pixels(tester))(400, 300);
      scroll.jumpTo(600);
      await tester.pump(); // One frame only: there must be no lag.
      final after = (await pixels(tester))(400, 300);
      expect(before.r, greaterThan(before.b));
      expect(after.b, greaterThan(after.r));
    });

    testWidgets('nested hosts refract inner glass', (tester) async {
      await tester.pumpWidget(
        app(
          const LiquidGlass(child: SizedBox(width: 200, height: 60)),
          backdrop: const LiquidGlassHost(
            backdrop: ColoredBox(color: Color(0xffdd2211)),
            child: Center(
              child: LiquidGlass(child: SizedBox(width: 300, height: 200)),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('paints a plain fill without a host', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Center(child: LiquidPane(child: Text('Hi'))),
        ),
      );
      expect(find.text('Hi'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('is opaque with reduced transparency', (tester) async {
      await tester.pumpWidget(
        app(
          const LiquidGlass(child: SizedBox(width: 200, height: 120)),
          theme: const LiquidThemeData(reducedTransparency: true),
        ),
      );
      await tester.pump();
      expect((await pixels(tester))(400, 300), const Color(0xffffffff));
    });

    testWidgets('stops asking for frames at rest', (tester) async {
      await tester.pumpWidget(app(LiquidButton(label: 'Go', onPressed: () {})));
      await tester.pumpAndSettle();
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  });

  group('controls', () {
    testWidgets('button taps, and ignores taps when disabled', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        app(LiquidButton(label: 'Go', onPressed: () => taps++)),
      );
      await tester.tap(find.byType(LiquidButton));
      await tester.pumpAndSettle();
      expect(taps, 1);
      await tester.pumpWidget(
        app(const LiquidButton(label: 'Go', onPressed: null)),
      );
      await tester.tap(find.byType(LiquidButton));
      expect(taps, 1);
    });

    testWidgets('switch toggles by tap and by drag', (tester) async {
      var on = false;
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, set) =>
              app(LiquidSwitch(value: on, onChanged: (v) => set(() => on = v))),
        ),
      );
      await tester.tap(find.byType(LiquidSwitch));
      await tester.pumpAndSettle();
      expect(on, isTrue);
      await tester.drag(find.byType(LiquidSwitch), const Offset(-60, 0));
      await tester.pumpAndSettle();
      expect(on, isFalse);
      // A short drag springs back.
      await tester.drag(find.byType(LiquidSwitch), const Offset(-40, 0));
      await tester.pumpAndSettle();
      expect(on, isFalse);
    });

    testWidgets('slider covers its range and snaps to steps', (tester) async {
      var value = 0.0;
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, set) => app(
            SizedBox(
              width: 300,
              child: LiquidSlider(
                value: value,
                max: 10,
                divisions: 10,
                onChanged: (v) => set(() => value = v),
              ),
            ),
          ),
        ),
      );
      final box = tester.getRect(find.byType(LiquidSlider));
      await tester.tapAt(box.centerRight - const Offset(2, 0));
      await tester.pumpAndSettle();
      expect(value, 10);
      await tester.tapAt(box.center);
      await tester.pumpAndSettle();
      expect(value, 5);
    });

    testWidgets('slider and segments mirror in right-to-left', (tester) async {
      double? value;
      String? segment;
      await tester.pumpWidget(
        app(
          direction: TextDirection.rtl,
          SizedBox(
            width: 300,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                LiquidSlider(value: 0.5, onChanged: (v) => value = v),
                LiquidSegments(
                  segments: const [
                    LiquidSegment('a', 'A'),
                    LiquidSegment('b', 'B'),
                    LiquidSegment('c', 'C'),
                  ],
                  selected: 'a',
                  onChanged: (v) => segment = v,
                ),
              ],
            ),
          ),
        ),
      );
      final slider = tester.getRect(find.byType(LiquidSlider));
      await tester.tapAt(slider.centerLeft + const Offset(2, 0));
      expect(value, 1);
      final row = tester.getRect(find.byType(LiquidSegments<String>));
      await tester.tapAt(row.centerLeft + const Offset(20, 0));
      expect(segment, 'c');
      await tester.pumpAndSettle();
    });

    testWidgets('segments select by drag', (tester) async {
      var selected = 0;
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, set) => app(
            SizedBox(
              width: 300,
              child: LiquidSegments(
                segments: const [
                  LiquidSegment(0, 'One'),
                  LiquidSegment(1, 'Two'),
                  LiquidSegment(2, 'Three'),
                ],
                selected: selected,
                onChanged: (v) => set(() => selected = v),
              ),
            ),
          ),
        ),
      );
      await tester.dragFrom(
        tester.getCenter(find.text('One')),
        const Offset(200, 0),
      );
      await tester.pumpAndSettle();
      expect(selected, 2);
    });

    testWidgets('stepper stops at its limits', (tester) async {
      var value = 1;
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, set) => app(
            LiquidStepper(
              value: value,
              max: 2,
              onChanged: (v) => set(() => value = v),
            ),
          ),
        ),
      );
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.byIcon(Icons.add_rounded));
        await tester.pump();
      }
      expect(value, 2);
    });

    testWidgets('dock selects, slides and reselects', (tester) async {
      var index = 0;
      int? again;
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, set) => app(
            LiquidDock(
              items: const [
                LiquidDockItem(icon: Icons.today, label: 'Today', badge: '3'),
                LiquidDockItem(icon: Icons.list, label: 'All'),
                LiquidDockItem(icon: Icons.check, label: 'Done'),
              ],
              selectedIndex: index,
              onSelected: (v) => set(() => index = v),
              onReselect: (v) => again = v,
            ),
          ),
        ),
      );
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(index, 2);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(again, 2);
      await tester.dragFrom(
        tester.getCenter(find.text('Done')),
        tester.getCenter(find.text('Today')) -
            tester.getCenter(find.text('Done')),
      );
      await tester.pumpAndSettle();
      expect(index, 0);
    });

    testWidgets('controls work from the keyboard', (tester) async {
      var on = false;
      var value = 0.5;
      await tester.pumpWidget(
        app(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LiquidSwitch(value: on, onChanged: (v) => on = v),
              LiquidSlider(value: value, onChanged: (v) => value = v),
            ],
          ),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      expect(on, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      expect(value, closeTo(0.55, 1e-9));
      await tester.pumpAndSettle();
    });

    testWidgets('controls announce themselves', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        app(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LiquidButton(label: 'Save', onPressed: () {}),
              LiquidSwitch(
                value: true,
                semanticLabel: 'Alarm',
                onChanged: (_) {},
              ),
              LiquidSlider(
                value: 0.4,
                semanticLabel: 'Volume',
                onChanged: (_) {},
              ),
            ],
          ),
        ),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Save')),
        isSemantics(isButton: true, hasTapAction: true, isEnabled: true),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Alarm')),
        isSemantics(isToggled: true, hasTapAction: true),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Volume')),
        isSemantics(value: '40%', hasIncreaseAction: true),
      );
      handle.dispose();
    });
  });

  group('overlays', () {
    late BuildContext page;
    Future<void> open(WidgetTester tester) => tester.pumpWidget(
      app(
        Builder(
          builder: (context) {
            page = context;
            return const SizedBox(width: 80, height: 40);
          },
        ),
      ),
    );

    testWidgets('sheet returns a value and closes by drag', (tester) async {
      await open(tester);
      final result = showLiquidSheet<int>(
        context: page,
        builder: (context) => LiquidButton(
          label: 'Pick',
          onPressed: () => Navigator.of(context).pop(7),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pick'));
      await tester.pumpAndSettle();
      expect(await result, 7);

      final second = showLiquidSheet<int>(
        context: page,
        builder: (_) => const SizedBox(height: 200, child: Text('Drag')),
      );
      await tester.pumpAndSettle();
      await tester.drag(find.text('Drag'), const Offset(0, 40));
      await tester.pumpAndSettle();
      expect(find.text('Drag'), findsOneWidget, reason: 'short drags return');
      await tester.fling(find.text('Drag'), const Offset(0, 150), 1500);
      await tester.pumpAndSettle();
      expect(find.text('Drag'), findsNothing);
      expect(await second, isNull);
    });

    testWidgets('alert completes with the action', (tester) async {
      await open(tester);
      final result = showLiquidAlert<bool>(
        context: page,
        title: 'Delete?',
        actions: const [
          LiquidAlertAction(label: 'Cancel', value: false),
          LiquidAlertAction(
            label: 'Delete',
            value: true,
            emphasis: LiquidEmphasis.destructive,
          ),
        ],
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(await result, isTrue);
    });

    testWidgets('menu chooses, and closes from outside', (tester) async {
      await open(tester);
      const items = [
        LiquidMenuItem(value: 1, label: 'One', checked: true),
        LiquidMenuItem(value: 2, label: 'Two', separated: true),
      ];
      final result = showLiquidMenu(context: page, items: items);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Two'));
      await tester.pumpAndSettle();
      expect(await result, 2);
      final dismissed = showLiquidMenu(context: page, items: items);
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(await dismissed, isNull);
    });
  });

  group('pickers', () {
    testWidgets('calendar picks a day and respects limits', (tester) async {
      DateTime? picked;
      await tester.pumpWidget(
        app(
          SizedBox(
            width: 340,
            child: LiquidCalendar(
              selected: DateTime(2024, 2, 10),
              firstDate: DateTime(2024, 2, 5),
              today: DateTime(2024, 2, 9),
              onChanged: (d) => picked = d,
            ),
          ),
        ),
      );
      expect(find.text('29'), findsOneWidget, reason: 'leap year');
      expect(find.text('30'), findsNothing);
      await tester.tap(find.text('4'));
      expect(picked, isNull);
      await tester.tap(find.text('29'));
      expect(picked, DateTime(2024, 2, 29));
      await tester.tap(find.byIcon(Icons.chevron_right_rounded));
      await tester.pumpAndSettle();
      expect(find.text('March 2024'), findsOneWidget);
      expect(find.text('31'), findsOneWidget);
    });

    testWidgets('time wheel keeps the half of the day', (tester) async {
      var time = const TimeOfDay(hour: 13, minute: 0);
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, set) => app(
            LiquidTimePicker(
              value: time,
              minuteInterval: 5,
              use24HourFormat: false,
              onChanged: (t) => set(() => time = t),
            ),
          ),
        ),
      );
      final hours = find.byType(LiquidWheelPicker).first;
      await tester.drag(hours, const Offset(0, -72));
      await tester.pumpAndSettle();
      expect(time.hour, greaterThan(13));
      expect(time.hour, lessThan(24));
      await tester.drag(
        find.byType(LiquidWheelPicker).last,
        const Offset(0, 60),
      );
      await tester.pumpAndSettle();
      expect(time.hour, lessThan(12));
    });
  });
}
