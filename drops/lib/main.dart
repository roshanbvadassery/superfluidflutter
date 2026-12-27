import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:superfluidflutter/superfluidflutter.dart';

import 'face.dart';
import 'session.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SuperfluidFlutter.ensureInitialized();
  runApp(DropsApp(session: Session()));
}

class DropsApp extends StatelessWidget {
  const DropsApp({super.key, required this.session});

  final Session session;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Drops',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(brightness: Brightness.dark),
    builder: (context, child) => LiquidTheme(
      data: const LiquidThemeData(brightness: Brightness.dark),
      child: child!,
    ),
    home: AnnotatedRegion(
      value: SystemUiOverlayStyle.light,
      child: TimerPage(session: session),
    ),
  );
}

class TimerPage extends StatefulWidget {
  const TimerPage({super.key, required this.session});

  final Session session;

  @override
  State<TimerPage> createState() => _TimerPageState();
}

class _TimerPageState extends State<TimerPage> {
  final DropField _field = DropField();
  final FaceMemory _memory = FaceMemory();
  int _returned = 0;
  int _minute = -1;

  Session get _session => widget.session;

  @override
  void dispose() {
    _field.dispose();
    _memory.dispose();
    super.dispose();
  }

  void _tick(double dt) {
    if (_session.running) {
      final returned = DropField.returned(_session.progress);
      if (returned > _returned) HapticFeedback.lightImpact();
      _returned = returned;
      // Refresh the spoken time once a minute, not once a frame.
      final minute = _session.secondsLeft ~/ 60;
      if (minute != _minute) setState(() => _minute = minute);
      if (_session.finished) {
        _session.complete();
        _field.burst(1500);
        HapticFeedback.heavyImpact();
      }
    }
    _field.step(
      dt,
      running: _session.running,
      progress: _session.progress,
      still: LiquidTheme.of(context).reducedMotion,
    );
  }

  static String _spoken(int seconds) =>
      '${seconds ~/ 60} minutes ${seconds % 60} seconds';

  void _toggle() {
    _session.toggle();
    _returned = 0;
    if (_session.running) _field.burst(700);
  }

  @override
  Widget build(BuildContext context) => Material(
    color: FacePainter.background,
    child: FrameLoop(
      onTick: _tick,
      // The outer host lets the controls refract the drops, which refract
      // the digits.
      child: LiquidGlassHost(
        backdrop: LiquidGlassHost(
          backdrop: LayoutBuilder(
            builder: (context, constraints) {
              final layout = FaceLayout(
                constraints.biggest,
                // The web page has a link above the digits.
                MediaQuery.paddingOf(context) +
                    const EdgeInsets.only(top: kIsWeb ? 36 : 0),
              );
              _field.area = layout.area;
              return CustomPaint(
                painter: FacePainter(_session, _field, layout, _memory),
                size: Size.infinite,
              );
            },
          ),
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (e) => _field.grab(e.pointer, e.localPosition),
            onPointerMove: (e) => _field.drag(e.pointer, e.localPosition),
            onPointerUp: (e) => _field.release(e.pointer),
            onPointerCancel: (e) => _field.release(e.pointer),
            child: ListenableBuilder(
              listenable: _session,
              builder: (context, _) => Semantics(
                container: true,
                label: 'Time left',
                value: _spoken(_session.secondsLeft),
                child: LiquidDrops(
                  drops: _field,
                  glow: _session.mood.colors[1],
                ),
              ),
            ),
          ),
        ),
        child: SafeArea(
          minimum: const EdgeInsets.only(bottom: 20),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: ListenableBuilder(
              listenable: _session,
              builder: (context, _) => _controls(),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _controls() {
    final running = _session.running;
    final picking = !running && (_session.fresh || _session.finished);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        IgnorePointer(
          ignoring: !picking,
          child: ExcludeSemantics(
            excluding: !picking,
            child: AnimatedOpacity(
              opacity: picking ? 1 : 0,
              duration: const Duration(milliseconds: 260),
              child: SizedBox(
                width: 300,
                child: LiquidSegments(
                  glass: true,
                  segments: const [
                    LiquidSegment(1, '1 min'),
                    LiquidSegment(5, '5 min'),
                    LiquidSegment(25, '25 min'),
                    LiquidSegment(50, '50 min'),
                  ],
                  selected: _session.minutes,
                  onChanged: _session.choose,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        LiquidToolbar(
          size: 68,
          spacing: running ? 24 : 3,
          actions: [
            LiquidToolbarAction(
              icon: Icons.palette_outlined,
              label: 'Change colors',
              onPressed: _session.nextMood,
            ),
            LiquidToolbarAction(
              icon: running ? Icons.pause_rounded : Icons.play_arrow_rounded,
              label: running ? 'Pause' : 'Start',
              onPressed: _toggle,
            ),
            LiquidToolbarAction(
              icon: Icons.replay_rounded,
              label: 'Reset',
              onPressed: _session.reset,
            ),
          ],
        ),
      ],
    );
  }
}
