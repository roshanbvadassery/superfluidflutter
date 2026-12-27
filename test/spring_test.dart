import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:superfluidflutter/src/spring.dart';

void main() {
  test('settles on the target', () {
    final spring = LiquidSpring(0)..target = 100;
    for (var i = 0; i < 240; i++) {
      spring.step(1 / 120, response: 0.3);
    }
    expect(spring.value, 100);
    expect(spring.active, isFalse);
  });

  test('gives the same answer at any frame rate', () {
    final fine = LiquidSpring(0)..target = 100;
    final coarse = LiquidSpring(0)..target = 100;
    for (var i = 0; i < 12; i++) {
      fine.step(1 / 120, response: 0.4);
    }
    for (var i = 0; i < 3; i++) {
      coarse.step(1 / 30, response: 0.4);
    }
    expect(fine.value, closeTo(coarse.value, 1e-6));
    expect(fine.velocity, closeTo(coarse.velocity, 1e-6));
  });

  test('keeps its speed when the target changes', () {
    final spring = LiquidSpring(0)..target = 100;
    spring.step(0.05, response: 0.3);
    final speed = spring.velocity;
    spring.target = -100;
    expect(spring.velocity, speed);
  });

  test('critical damping never overshoots', () {
    final spring = LiquidSpring(0)..target = 1;
    for (var i = 0; i < 300; i++) {
      spring.step(1 / 120, response: 0.25, damping: 1);
      expect(spring.value, lessThanOrEqualTo(1));
    }
  });

  test('a stalled app finishes instead of exploding', () {
    final spring = LiquidSpring(0)..target = 10;
    spring.step(30, response: 0.3);
    expect(spring.value, 10);
  });

  testWidgets('a tap raises the lens, then lets it rest', (tester) async {
    final motion = LensMotion(tester, LensProfile.toggle, 0)..tapTo(22);
    var highest = 0.0;
    motion.addListener(() {
      if (motion.lift > highest) highest = motion.lift;
    });
    await tester.pumpAndSettle(const Duration(milliseconds: 8));
    expect(highest, greaterThan(0.6));
    expect(motion.lift, 0);
    expect(motion.position, 22);
    motion.dispose();
  });

  test('raised sizes match the reference', () {
    final toggle = LensProfile.toggle.extent(const Size(37, 24), 1);
    expect(toggle.width, closeTo(58, 1e-3));
    expect(toggle.height, closeTo(38.333, 1e-3));
    expect(LensProfile.tab.extent(const Size(80, 50), 1), const Size(96, 66));
  });
}
