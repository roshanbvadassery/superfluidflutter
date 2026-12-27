import 'dart:ui';

import 'package:drops/main.dart';
import 'package:drops/session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:superfluidflutter/superfluidflutter.dart';

void main() {
  var now = DateTime(2027);
  setUp(() => now = DateTime(2027));

  test('counts down, pauses, resumes and resets', () {
    final session = Session(now: () => now)..choose(5);
    expect(session.secondsLeft, 300);
    session.toggle();
    now = now.add(const Duration(seconds: 90));
    expect(session.secondsLeft, 210);
    session.toggle();
    now = now.add(const Duration(hours: 1));
    expect(session.secondsLeft, 210, reason: 'paused time does not count');
    session.toggle();
    now = now.add(const Duration(hours: 1));
    expect(session.secondsLeft, 0);
    expect(session.finished, isTrue);
    session.reset();
    expect(session.secondsLeft, 300);
  });

  test('one small drop returns after each fifth', () {
    expect(DropField.returned(0), 0);
    expect(DropField.returned(0.19), 0);
    expect(DropField.returned(0.2), 1);
    expect(DropField.returned(0.61), 3);
    expect(DropField.returned(1), 5);
  });

  test('a violent throw neither tears the drop nor loses it', () {
    final field = DropField()..area = const Rect.fromLTWH(0, 100, 400, 480);
    void run(int frames) {
      for (var i = 0; i < frames; i++) {
        field.step(1 / 60, running: false, progress: 0);
      }
    }

    run(30);
    field.grab(1, field.value.first.center);
    for (var i = 0; i < 20; i++) {
      field.drag(1, Offset(i.isEven ? 0 : 400, i.isEven ? 0 : 800));
      run(2);
      final [main, tail, ...] = field.value;
      expect((main.center - tail.center).distance, lessThan(main.radius * 1.2));
    }
    field.release(1);
    run(600);
    expect(
      const Rect.fromLTWH(0, 100, 400, 480).contains(field.value.first.center),
      isTrue,
    );
  });

  testWidgets('starts, finishes and can start again', (tester) async {
    await SuperfluidFlutter.ensureInitialized();
    tester.view
      ..physicalSize = const Size(402, 874)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final session = Session(now: () => now);
    await tester.pumpWidget(DropsApp(session: session));
    await tester.pump(const Duration(milliseconds: 100));

    Future<void> press(String label) async {
      await tester.tap(find.bySemanticsLabel(label));
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    await tester.tap(find.text('1 min'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(session.minutes, 1);
    await press('Start');
    expect(session.running, isTrue);
    now = now.add(const Duration(minutes: 2));
    await tester.pump(const Duration(milliseconds: 16));
    expect(session.running, isFalse);
    expect(session.secondsLeft, 0);
    await press('Start');
    expect(session.secondsLeft, 60);
    await press('Change colors');
    expect(session.mood, Mood.lagoon);
    await press('Reset');
    expect(session.fresh, isTrue);
    expect(tester.takeException(), isNull);
  });
}
